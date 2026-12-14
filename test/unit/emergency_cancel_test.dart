import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_models.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';

/// SMS results arrive only when the test completes them, like a slow radio.
class SlowSmsGateway implements EmergencyGateway {
  final pending = <Completer<ActionStatus>>[];
  final sms = <String>[];
  final calls = <String>[];
  int composed = 0;

  @override
  Future<bool> canSendSmsAutomatically() async => true;
  @override
  Future<bool> canCallAutomatically() async => true;
  @override
  Future<ActionStatus> sendSms(String phone, String message) {
    sms.add(phone);
    final c = Completer<ActionStatus>();
    pending.add(c);
    return c.future;
  }

  @override
  Future<ActionStatus> composeSms(List<String> phones, String message) async {
    composed++;
    return ActionStatus.needsUser;
  }

  @override
  Future<ActionStatus> placeCall(String phone) async {
    calls.add(phone);
    return ActionStatus.success;
  }

  @override
  Future<ActionStatus> openDialer(String phone) async => ActionStatus.needsUser;
  @override
  Future<LocationFix?> currentLocation(Duration timeout) async => null;
}

const contacts = [
  EmergencyContact(id: 'a', name: 'A', phone: '+97455550001', priority: 1),
  EmergencyContact(id: 'b', name: 'B', phone: '+97455550002', priority: 2),
];

void main() {
  test('the call does not wait for the radio to report the SMS as sent', () {
    fakeAsync((fa) {
      final gw = SlowSmsGateway();
      final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => contacts);
      wf.startCountdown(EmergencyTrigger.manualSos);
      wf.requestHelpNow();
      fa.flushMicrotasks();
      expect(gw.sms.length, 2);
      expect(gw.calls, ['+97455550001']);
      expect(wf.phase, isNot(EmergencyPhase.completed));
      for (final c in gw.pending) {
        c.complete(ActionStatus.success);
      }
      fa.flushMicrotasks();
      expect(wf.phase, EmergencyPhase.completed);
    });
  });

  test('cancel while SMS are in flight stops at once: no retry, no messaging app', () {
    fakeAsync((fa) {
      final gw = SlowSmsGateway();
      EmergencySummary? summary;
      var finishedCount = 0;
      final wf = EmergencyWorkflow(
        gateway: gw,
        contactsLoader: () async => contacts,
        onFinished: (s) {
          summary = s;
          finishedCount++;
        },
      );
      wf.startCountdown(EmergencyTrigger.manualSos);
      wf.requestHelpNow();
      fa.flushMicrotasks();
      expect(wf.isActive, isTrue);

      wf.cancel();
      expect(wf.phase, EmergencyPhase.cancelled);
      expect(wf.isActive, isFalse);
      expect(summary!.cancelledByUser, isTrue);

      // The radio later reports a failure: its real result is shown, but
      // nothing else is attempted.
      for (final c in gw.pending) {
        c.complete(ActionStatus.failed);
      }
      fa.elapse(const Duration(minutes: 5));
      expect(gw.sms.length, 2);
      expect(gw.composed, 0);
      expect(wf.phase, EmergencyPhase.cancelled);
      expect(wf.results.map((r) => r.sms), everyElement(ActionStatus.failed));
      expect(finishedCount, 1);
    });
  });

  test('cancel before the call is placed skips the call', () {
    fakeAsync((fa) {
      final gw = SlowSmsGateway();
      final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => contacts);
      wf.startCountdown(EmergencyTrigger.manualSos);
      wf.requestHelpNow();
      wf.cancel();
      fa.flushMicrotasks();
      fa.elapse(const Duration(minutes: 1));
      expect(wf.phase, EmergencyPhase.cancelled);
      expect(gw.calls, isEmpty);
    });
  });

  test('a cancelled run never acts on a new one after dismiss', () {
    fakeAsync((fa) {
      final gw = SlowSmsGateway();
      final wf = EmergencyWorkflow(gateway: gw, contactsLoader: () async => contacts);
      wf.startCountdown(EmergencyTrigger.manualSos);
      wf.requestHelpNow();
      fa.flushMicrotasks();
      final firstRun = [...gw.pending];
      wf.cancel();
      wf.dismiss();
      wf.startCountdown(EmergencyTrigger.manualSos);
      expect(wf.phase, EmergencyPhase.countdown);

      for (final c in firstRun) {
        c.complete(ActionStatus.success);
      }
      fa.flushMicrotasks();
      expect(wf.phase, EmergencyPhase.countdown);
      expect(wf.results, isEmpty);
      expect(gw.calls.length, 1);
      wf.cancel();
    });
  });
}
