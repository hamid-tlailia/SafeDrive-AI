import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_models.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';

/// Per-number scripted results (test fixture).
class ScriptedGateway implements EmergencyGateway {
  ScriptedGateway({this.auto = true, this.sms = const {}, this.call = ActionStatus.success, this.throwOnSms = false});
  final bool auto;
  final Map<String, ActionStatus> sms;
  final ActionStatus call;
  final bool throwOnSms;

  @override
  Future<bool> canSendSmsAutomatically() async => auto;
  @override
  Future<bool> canCallAutomatically() async => auto;
  @override
  Future<ActionStatus> sendSms(String phone, String message) async {
    if (throwOnSms) throw Exception('radio off');
    return sms[phone] ?? ActionStatus.success;
  }

  @override
  Future<ActionStatus> composeSms(List<String> phones, String message) async => ActionStatus.needsUser;
  @override
  Future<ActionStatus> placeCall(String phone) async => call;
  @override
  Future<ActionStatus> openDialer(String phone) async => ActionStatus.needsUser;
  @override
  Future<LocationFix?> currentLocation(Duration timeout) async => null;
}

const a = EmergencyContact(id: 'a', name: 'A', phone: '+97455550001', priority: 1);
const b = EmergencyContact(id: 'b', name: 'B', phone: '+97455550002', priority: 2);

EmergencySummary run(ScriptedGateway gw, List<EmergencyContact> cs, {bool call = true}) {
  late EmergencySummary out;
  fakeAsync((fa) {
    final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => cs, onFinished: (s) => out = s)
      ..config = EmergencyConfig(sosCountdownSec: 0, callPrimaryContact: call, smsRetryDelay: Duration.zero);
    wf.startCountdown(EmergencyTrigger.manualSos);
    fa.flushMicrotasks();
    fa.elapse(const Duration(seconds: 1));
    expect(wf.phase, isNot(EmergencyPhase.countdown));
  });
  return out;
}

void main() {
  test('all SMS accepted + call started => allSucceeded', () {
    final s = run(ScriptedGateway(), [a, b]);
    expect(s.phase, EmergencyPhase.completed);
    expect(s.outcome, EmergencyOutcome.allSucceeded);
  });

  test('12: one SMS failed => partial, never all-success (workflow still "completed")', () {
    final s = run(ScriptedGateway(sms: {b.phone: ActionStatus.failed}), [a, b]);
    expect(s.phase, EmergencyPhase.completed, reason: 'completion != delivery');
    expect(s.outcome, EmergencyOutcome.partial);
    expect(s.results.firstWhere((r) => r.contact.id == 'b').sms, ActionStatus.failed);
  });

  test('every SMS failed and call failed => failed', () {
    final s = run(
        ScriptedGateway(sms: {a.phone: ActionStatus.failed, b.phone: ActionStatus.failed}, call: ActionStatus.failed),
        [a, b]);
    expect(s.outcome, EmergencyOutcome.failed);
  });

  test('SMS gateway throwing is recorded as failed, not success', () {
    final s = run(ScriptedGateway(throwOnSms: true), [a]);
    expect(s.results.single.sms, ActionStatus.failed);
    expect(s.outcome, EmergencyOutcome.partial); // call started, SMS failed
  });

  test('13: no contacts => noContacts outcome, nothing claimed', () {
    final s = run(ScriptedGateway(), const []);
    expect(s.outcome, EmergencyOutcome.noContacts);
    expect(s.results, isEmpty);
  });

  test('13: SMS permission unavailable => partial with unavailable per contact', () {
    final s = run(ScriptedGateway(sms: {a.phone: ActionStatus.unavailable, b.phone: ActionStatus.unavailable}), [a, b]);
    expect(s.results.map((r) => r.sms), everyElement(ActionStatus.unavailable));
    expect(s.outcome, EmergencyOutcome.partial); // only the call started
  });

  test('no automatic SMS/call (composer + dialer) => awaitingUser, not success', () {
    final s = run(ScriptedGateway(auto: false), [a, b]);
    expect(s.results.map((r) => r.sms), everyElement(ActionStatus.needsUser));
    expect(s.results.first.call, ActionStatus.needsUser);
    expect(s.outcome, EmergencyOutcome.awaitingUser);
  });

  test('call disabled: only SMS are required', () {
    final s = run(ScriptedGateway(call: ActionStatus.failed), [a], call: false);
    expect(s.outcome, EmergencyOutcome.allSucceeded);
  });

  test('cancel during dispatch => cancelled; unstarted actions marked skipped, not pending', () {
    fakeAsync((fa) {
      EmergencySummary? out;
      final wf = EmergencyWorkflow(
          gateway: ScriptedGateway(), contactsLoader: () async => const [a, b], onFinished: (s) => out = s)
        ..config = const EmergencyConfig(sosCountdownSec: 0, smsRetryDelay: Duration.zero);
      wf.startCountdown(EmergencyTrigger.manualSos);
      wf.cancel();
      fa.flushMicrotasks();
      fa.elapse(const Duration(seconds: 1));
      expect(out!.outcome, EmergencyOutcome.cancelled);
      expect(wf.results.any((r) => r.sms == ActionStatus.pending || r.call == ActionStatus.pending), isFalse);
    });
  });

  group('computeOutcome', () {
    ContactResult r(ActionStatus sms, [ActionStatus call = ActionStatus.skipped]) =>
        ContactResult(contact: a, sms: sms, call: call);
    test('success + needsUser => awaitingUser', () {
      expect(computeOutcome(results: [r(ActionStatus.success, ActionStatus.needsUser)], cancelled: false, callRequired: true),
          EmergencyOutcome.awaitingUser);
    });
    test('needsUser + failed => partial', () {
      expect(computeOutcome(results: [r(ActionStatus.needsUser, ActionStatus.failed)], cancelled: false, callRequired: true),
          EmergencyOutcome.partial);
    });
  });
}
