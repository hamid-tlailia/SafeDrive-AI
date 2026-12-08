import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/geo.dart';
import 'emergency_models.dart';

/// Platform side of the emergency workflow. Implementations must report the
/// *real* outcome of each action — never optimistic success.
abstract class EmergencyGateway {
  /// Whether SMS can be sent without user interaction on this device.
  Future<bool> canSendSmsAutomatically();

  /// Whether a phone call can be started without user interaction.
  Future<bool> canCallAutomatically();

  /// Sends an SMS and resolves when the OS reports the result.
  Future<ActionStatus> sendSms(String phone, String message);

  /// Opens the system SMS composer (user must press send).
  Future<ActionStatus> composeSms(List<String> phones, String message);

  /// Starts a call. Success means the dial was initiated, not answered.
  Future<ActionStatus> placeCall(String phone);

  /// Opens the dialer with the number pre-filled (user must press call).
  Future<ActionStatus> openDialer(String phone);

  Future<LocationFix?> currentLocation(Duration timeout);
}

enum EmergencyPhase { idle, countdown, locating, notifying, calling, completed, cancelled }

class EmergencyConfig {
  const EmergencyConfig({
    this.crashCountdownSec = 30,
    this.sosCountdownSec = 5,
    this.callPrimaryContact = true,
    this.messageTemplate = defaultTemplateAr,
    this.locale = 'ar',
    this.profileLine,
  });

  final int crashCountdownSec;
  final int sosCountdownSec;
  final bool callPrimaryContact;
  final String messageTemplate;
  final String locale;

  /// Optional driver info line (only when the user enabled sharing).
  final String? profileLine;

  static const defaultTemplateAr =
      'رسالة طوارئ من SafeDrive AI: قد أحتاج إلى مساعدة عاجلة أثناء القيادة. يُرجى التواصل معي فوراً.';
  static const defaultTemplateEn =
      'SafeDrive AI emergency alert: I may need urgent help while driving. Please contact me immediately.';
}

class EmergencySummary {
  const EmergencySummary({
    required this.trigger,
    required this.startedAt,
    required this.endedAt,
    required this.phase,
    required this.results,
    required this.location,
    required this.cancelledByUser,
  });

  final EmergencyTrigger trigger;
  final DateTime startedAt;
  final DateTime endedAt;
  final EmergencyPhase phase;
  final List<ContactResult> results;
  final LocationFix? location;
  final bool cancelledByUser;
}

/// Emergency orchestration state machine:
/// idle → countdown → locating → notifying → calling → completed
///                 ↘ cancelled (any time before completion)
class EmergencyWorkflow extends ChangeNotifier {
  EmergencyWorkflow({
    required this.gateway,
    required this.contactsLoader,
    this.onFinished,
  });

  final EmergencyGateway gateway;
  final Future<List<EmergencyContact>> Function() contactsLoader;
  final void Function(EmergencySummary)? onFinished;

  EmergencyConfig config = const EmergencyConfig();

  EmergencyPhase _phase = EmergencyPhase.idle;
  EmergencyTrigger? _trigger;
  int _remaining = 0;
  Timer? _timer;
  DateTime? _startedAt;
  LocationFix? _location;
  List<ContactResult> _results = const [];
  bool _cancelRequested = false;
  String? _message;
  bool _noContacts = false;

  EmergencyPhase get phase => _phase;
  EmergencyTrigger? get trigger => _trigger;
  int get remainingSeconds => _remaining;
  LocationFix? get location => _location;
  List<ContactResult> get results => _results;
  bool get noContacts => _noContacts;
  bool get isActive =>
      _phase != EmergencyPhase.idle && _phase != EmergencyPhase.completed && _phase != EmergencyPhase.cancelled;

  /// Crash or manual SOS: start a cancellable countdown before dispatch.
  void startCountdown(EmergencyTrigger trigger) {
    if (isActive) return;
    _reset();
    _trigger = trigger;
    _startedAt = DateTime.now();
    _remaining = trigger == EmergencyTrigger.manualSos ? config.sosCountdownSec : config.crashCountdownSec;
    _phase = EmergencyPhase.countdown;
    notifyListeners();
    if (_remaining <= 0) {
      unawaited(_dispatch());
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      _remaining -= 1;
      if (_remaining <= 0) {
        t.cancel();
        unawaited(_dispatch());
      } else {
        notifyListeners();
      }
    });
  }

  /// Driver pressed "I'm OK" / cancel.
  void cancel() {
    if (!isActive) return;
    _timer?.cancel();
    _cancelRequested = true;
    if (_phase == EmergencyPhase.countdown) {
      _phase = EmergencyPhase.cancelled;
      notifyListeners();
      _finish(cancelled: true);
    } else {
      // Dispatch in progress: remaining steps will be skipped.
      notifyListeners();
    }
  }

  /// Driver pressed "Request help": skip the remaining countdown.
  void requestHelpNow() {
    if (_phase != EmergencyPhase.countdown) return;
    _timer?.cancel();
    unawaited(_dispatch());
  }

  /// Dismiss a finished workflow so a new one can start.
  void dismiss() {
    if (isActive) return;
    _reset();
    notifyListeners();
  }

  void _reset() {
    _timer?.cancel();
    _phase = EmergencyPhase.idle;
    _trigger = null;
    _remaining = 0;
    _location = null;
    _results = const [];
    _cancelRequested = false;
    _message = null;
    _noContacts = false;
  }

  String buildMessage(LocationFix? loc) {
    final b = StringBuffer(config.messageTemplate.trim());
    if (config.profileLine != null && config.profileLine!.isNotEmpty) b.write('\n${config.profileLine}');
    final ar = config.locale == 'ar';
    if (loc != null) {
      b.write('\n${ar ? 'الموقع' : 'Location'}: ${mapsLink(loc.lat, loc.lon)}');
      if (loc.accuracyM != null) {
        b.write('\n${ar ? 'الدقة' : 'Accuracy'}: ±${loc.accuracyM!.round()} ${ar ? 'م' : 'm'}');
      }
      final ts = DateFormat('yyyy-MM-dd HH:mm').format(loc.time.toLocal());
      b.write('\n${ar ? 'وقت الموقع' : 'Location time'}: $ts');
      if (loc.lastKnown) b.write(ar ? ' (آخر موقع معروف)' : ' (last known)');
    } else {
      b.write(ar ? '\nالموقع غير متاح حالياً.' : '\nLocation currently unavailable.');
    }
    return b.toString();
  }

  Future<void> _dispatch() async {
    if (_cancelRequested) return;
    _phase = EmergencyPhase.locating;
    notifyListeners();

    final contacts = [...await contactsLoader()]..sort((a, b) => a.priority.compareTo(b.priority));
    _results = contacts.map((c) => ContactResult(contact: c)).toList();
    if (config.callPrimaryContact && _results.isNotEmpty) {
      _results[0] = _results[0].copyWith(call: ActionStatus.pending);
    }
    _noContacts = contacts.isEmpty;

    try {
      _location = await gateway.currentLocation(const Duration(seconds: 10));
    } catch (_) {
      _location = null;
    }
    if (_cancelRequested) return _finish(cancelled: true);

    _message = buildMessage(_location);
    _phase = EmergencyPhase.notifying;
    notifyListeners();

    if (contacts.isNotEmpty) {
      final auto = await gateway.canSendSmsAutomatically();
      if (auto) {
        for (var i = 0; i < _results.length; i++) {
          if (_cancelRequested) {
            _results[i] = _results[i].copyWith(sms: ActionStatus.skipped);
            continue;
          }
          _results = [..._results]..[i] = _results[i].copyWith(sms: ActionStatus.inProgress);
          notifyListeners();
          ActionStatus st;
          try {
            st = await gateway.sendSms(_results[i].contact.phone, _message!);
          } catch (_) {
            st = ActionStatus.failed;
          }
          _results = [..._results]..[i] = _results[i].copyWith(sms: st);
          notifyListeners();
        }
      } else {
        ActionStatus st;
        try {
          st = await gateway.composeSms(contacts.map((c) => c.phone).toList(), _message!);
        } catch (_) {
          st = ActionStatus.failed;
        }
        _results = _results.map((r) => r.copyWith(sms: st)).toList();
        notifyListeners();
      }
    }
    if (_cancelRequested) return _finish(cancelled: true);

    if (config.callPrimaryContact && contacts.isNotEmpty) {
      _phase = EmergencyPhase.calling;
      _results = [..._results]..[0] = _results[0].copyWith(call: ActionStatus.inProgress);
      notifyListeners();
      ActionStatus st;
      try {
        st = await gateway.canCallAutomatically()
            ? await gateway.placeCall(contacts.first.phone)
            : await gateway.openDialer(contacts.first.phone);
      } catch (_) {
        st = ActionStatus.failed;
      }
      _results = [..._results]..[0] = _results[0].copyWith(call: st);
    }
    _phase = EmergencyPhase.completed;
    notifyListeners();
    _finish(cancelled: false);
  }

  void _finish({required bool cancelled}) {
    if (cancelled) {
      _phase = EmergencyPhase.cancelled;
      notifyListeners();
    }
    onFinished?.call(EmergencySummary(
      trigger: _trigger ?? EmergencyTrigger.manualSos,
      startedAt: _startedAt ?? DateTime.now(),
      endedAt: DateTime.now(),
      phase: _phase,
      results: _results,
      location: _location,
      cancelledByUser: cancelled,
    ));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
