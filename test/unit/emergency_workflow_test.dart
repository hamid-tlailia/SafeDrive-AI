import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_models.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';

class FakeGateway implements EmergencyGateway {
  FakeGateway({this.auto = true, this.smsResult = ActionStatus.success, this.loc});
  final bool auto;
  final ActionStatus smsResult;
  final LocationFix? loc;
  final sms = <String>[];
  final calls = <String>[];
  String? lastMessage;

  @override
  Future<bool> canSendSmsAutomatically() async => auto;
  @override
  Future<bool> canCallAutomatically() async => auto;
  @override
  Future<ActionStatus> sendSms(String phone, String message) async {
    sms.add(phone);
    lastMessage = message;
    return smsResult;
  }

  @override
  Future<ActionStatus> composeSms(List<String> phones, String message) async => ActionStatus.needsUser;
  @override
  Future<ActionStatus> placeCall(String phone) async {
    calls.add(phone);
    return ActionStatus.success;
  }

  @override
  Future<ActionStatus> openDialer(String phone) async => ActionStatus.needsUser;
  @override
  Future<LocationFix?> currentLocation(Duration timeout) async => loc;
}

const contacts = [
  EmergencyContact(id: 'b', name: 'B', phone: '+97455550002', priority: 2),
  EmergencyContact(id: 'a', name: 'A', phone: '+97455550001', priority: 1),
];

void main() {
  test('I am OK during countdown cancels without contacting anyone', () {
    fakeAsync((fa) {
      final gw = FakeGateway();
      EmergencySummary? summary;
      final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => contacts, onFinished: (s) => summary = s);
      wf.startCountdown(EmergencyTrigger.crash);
      fa.elapse(const Duration(seconds: 10));
      expect(wf.remainingSeconds, 20);
      wf.cancel();
      fa.elapse(const Duration(seconds: 60));
      expect(wf.phase, EmergencyPhase.cancelled);
      expect(gw.sms, isEmpty);
      expect(gw.calls, isEmpty);
      expect(summary!.cancelledByUser, isTrue);
    });
  });

  test('countdown expiry notifies contacts by priority and calls primary', () {
    fakeAsync((fa) {
      final gw = FakeGateway(loc: LocationFix(lat: 25.2854, lon: 51.531, time: DateTime(2026), accuracyM: 8));
      final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => contacts);
      wf.startCountdown(EmergencyTrigger.crash);
      fa.elapse(const Duration(seconds: 31));
      fa.flushMicrotasks();
      expect(wf.phase, EmergencyPhase.completed);
      expect(gw.sms, ['+97455550001', '+97455550002']);
      expect(gw.calls, ['+97455550001']);
      expect(gw.lastMessage, contains('https://maps.google.com/?q=25.285400,51.531000'));
      expect(gw.lastMessage, contains('±8'));
      expect(wf.results.every((r) => r.sms == ActionStatus.success), isTrue);
    });
  });

  test('failed SMS is reported as failed, never as success', () {
    fakeAsync((fa) {
      final gw = FakeGateway(smsResult: ActionStatus.failed);
      final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => contacts);
      wf.startCountdown(EmergencyTrigger.manualSos);
      fa.elapse(const Duration(seconds: 6));
      fa.flushMicrotasks();
      expect(wf.results.map((r) => r.sms), everyElement(ActionStatus.failed));
    });
  });

  test('request help skips remaining countdown', () {
    fakeAsync((fa) {
      final gw = FakeGateway();
      final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => contacts);
      wf.startCountdown(EmergencyTrigger.crash);
      fa.elapse(const Duration(seconds: 2));
      wf.requestHelpNow();
      fa.flushMicrotasks();
      expect(wf.phase, EmergencyPhase.completed);
      expect(gw.sms.length, 2);
    });
  });

  test('without automatic SMS capability, composer is used and marked needsUser', () {
    fakeAsync((fa) {
      final gw = FakeGateway(auto: false);
      final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => contacts);
      wf.startCountdown(EmergencyTrigger.manualSos);
      fa.elapse(const Duration(seconds: 6));
      fa.flushMicrotasks();
      expect(gw.sms, isEmpty);
      expect(wf.results.map((r) => r.sms), everyElement(ActionStatus.needsUser));
      expect(wf.results.first.call, ActionStatus.needsUser);
    });
  });

  test('no location => message says unavailable', () {
    final wf = EmergencyWorkflow(gateway: FakeGateway(), contactsLoader: () async => contacts);
    expect(wf.buildMessage(null), contains('غير متاح'));
  });

  test('no contacts => completes with noContacts flag', () {
    fakeAsync((fa) {
      final wf = EmergencyWorkflow(gateway: FakeGateway(), contactsLoader: () async => []);
      wf.startCountdown(EmergencyTrigger.manualSos);
      fa.elapse(const Duration(seconds: 6));
      fa.flushMicrotasks();
      expect(wf.noContacts, isTrue);
      expect(wf.phase, EmergencyPhase.completed);
    });
  });

  test('phone validation', () {
    expect(normalisePhone('+974 5555-0001'), '+97455550001');
    expect(normalisePhone('abc'), isNull);
    expect(normalisePhone('+97455550001; rm'), isNull);
    expect(maskPhone('+97455550001'), '+974****0001');
  });

  test('numbers picked from the address book are cleaned, then still validated', () {
    expect(cleanPickedPhone('+974 5555-1234'), '+97455551234');
    expect(cleanPickedPhone('٠٠٩٧٤ ٥٥٥٥ ١٢٣٤'), '+97455551234');
    expect(cleanPickedPhone('(0097) 4-555'), '+974555');
    expect(cleanPickedPhone('5555 1234'), '55551234');
    expect(normalisePhone(cleanPickedPhone('*#06#; DROP TABLE')), isNull);
    expect(normalisePhone(cleanPickedPhone('555+1234')), '5551234');
  });
}
