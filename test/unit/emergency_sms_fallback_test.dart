import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/core/platform/native_bridge.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_models.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';

/// Gateway whose automatic SMS is refused (like a phone with no default
/// SMS SIM). Test fixture; nothing is sent.
class _RefusedSmsGw implements EmergencyGateway {
  _RefusedSmsGw({this.composeResult = ActionStatus.needsUser});
  final ActionStatus composeResult;
  final composed = <List<String>>[];
  @override
  Future<bool> canSendSmsAutomatically() async => true;
  @override
  Future<bool> canCallAutomatically() async => true;
  @override
  Future<ActionStatus> sendSms(String p, String m) async => ActionStatus.unavailable;
  @override
  Future<ActionStatus> composeSms(List<String> p, String m) async {
    composed.add(p);
    return composeResult;
  }

  @override
  Future<ActionStatus> placeCall(String p) async => ActionStatus.success;
  @override
  Future<ActionStatus> openDialer(String p) async => ActionStatus.needsUser;
  @override
  Future<LocationFix?> currentLocation(Duration t) async => null;
}

/// First automatic attempt fails (no signal), later ones succeed.
class _FlakyGw extends _RefusedSmsGw {
  _FlakyGw(this.failFirst);
  final int failFirst;
  final attempts = <String, int>{};
  final order = <String>[];
  @override
  Future<ActionStatus> sendSms(String p, String m) async {
    final n = attempts[p] = (attempts[p] ?? 0) + 1;
    order.add('sms');
    return n <= failFirst ? ActionStatus.failed : ActionStatus.success;
  }

  @override
  Future<ActionStatus> placeCall(String p) async {
    order.add('call');
    return ActionStatus.success;
  }
}

const _c = [
  EmergencyContact(id: '1', name: 'A', phone: '+97455550001', priority: 1),
  EmergencyContact(id: '2', name: 'B', phone: '+97455550002', priority: 2),
];

Future<EmergencyWorkflow> _run(EmergencyGateway gw) async {
  final em = EmergencyWorkflow(gateway: gw, contactsLoader: () async => _c)
    ..config = const EmergencyConfig(sosCountdownSec: 0, smsRetryDelay: Duration.zero);
  em.startCountdown(EmergencyTrigger.manualSos);
  for (var i = 0; i < 100 && em.phase != EmergencyPhase.completed; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  return em;
}

void main() {
  group('native result strings carry a reason after the status', () {
    test('mapping', () {
      expect(NativeBridge.statusOf('success'), ActionStatus.success);
      expect(NativeBridge.statusOf('needsUser'), ActionStatus.needsUser);
      expect(NativeBridge.statusOf('unavailable'), ActionStatus.unavailable);
      expect(NativeBridge.statusOf('unavailable:sub_2:SecurityException:x'), ActionStatus.unavailable);
      expect(NativeBridge.statusOf('failed:radio_code_1_sub_1'), ActionStatus.failed);
      // A native error is a failure, not a silent "unavailable".
      expect(NativeBridge.statusOf(null), ActionStatus.failed);
    });
  });

  test('refused automatic SMS opens the messaging app for those contacts and is not reported as done', () async {
    final gw = _RefusedSmsGw();
    final em = await _run(gw);
    expect(gw.composed, [
      ['+97455550001', '+97455550002'],
    ]);
    // The automatic failure stays visible; the fallback is reported apart.
    expect(em.results.map((r) => r.sms), everyElement(ActionStatus.unavailable));
    expect(em.smsFallbackOpened, isTrue);
    expect(em.outcome, isNot(EmergencyOutcome.allSucceeded));
  });

  test('if the messaging app cannot open either, the failure stays visible', () async {
    final gw = _RefusedSmsGw(composeResult: ActionStatus.failed);
    final em = await _run(gw);
    expect(em.results.map((r) => r.sms), everyElement(ActionStatus.unavailable));
    expect(em.smsFallbackOpened, isFalse);
    expect(em.outcome, isNot(EmergencyOutcome.allSucceeded));
  });

  test('failed SMS is retried automatically, after the call, without any tap', () async {
    final gw = _FlakyGw(1);
    final em = await _run(gw);
    expect(em.results.map((r) => r.sms), everyElement(ActionStatus.success));
    expect(gw.attempts.values, everyElement(2));
    expect(gw.order.indexOf('call'), 2, reason: 'call is not delayed by retries');
    expect(gw.composed, isEmpty, reason: 'no manual step needed');
    expect(em.outcome, EmergencyOutcome.allSucceeded);
  });

  test('retries are limited; still failing => messaging app as last resort', () async {
    final gw = _FlakyGw(99);
    final em = await _run(gw);
    expect(gw.attempts.values, everyElement(3)); // 1 + 2 retries
    expect(em.results.map((r) => r.sms), everyElement(ActionStatus.failed));
    expect(em.smsFallbackOpened, isTrue);
  });
}
