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

/// Workflow progress. `completed` means the workflow FINISHED running; it
/// says nothing about delivery. See [EmergencyOutcome] for the result.
enum EmergencyPhase { idle, countdown, locating, notifying, calling, completed, cancelled }

/// Truthful result of a finished workflow, over the REQUIRED actions (an SMS
/// to every contact, plus the call to the primary contact when enabled).
/// "Success" for a call means dialing started, never that it was answered;
/// for an SMS it means the phone's radio accepted it, not that it arrived.
enum EmergencyOutcome {
  /// Every required action was accepted by the phone.
  allSucceeded,

  /// Some succeeded, others failed / were unavailable / await the user.
  partial,

  /// Nothing succeeded and nothing is waiting for the user.
  failed,

  /// No emergency contacts: nothing could be sent.
  noContacts,

  /// Nothing failed, but some actions wait for the user (SMS composer or
  /// dialer opened: press send / call).
  awaitingUser,

  /// Cancelled by the user (actions already done stay done).
  cancelled,
}

/// Computes the outcome from per-contact results. Pure function.
EmergencyOutcome computeOutcome({
  required List<ContactResult> results,
  required bool cancelled,
  required bool callRequired,
}) {
  if (cancelled) return EmergencyOutcome.cancelled;
  if (results.isEmpty) return EmergencyOutcome.noContacts;
  final required = <ActionStatus>[
    for (final r in results) r.sms,
    if (callRequired) results.first.call,
  ];
  final ok = required.where((s) => s == ActionStatus.success).length;
  final waiting = required.where((s) => s == ActionStatus.needsUser).length;
  final bad = required.length - ok - waiting;
  if (ok == required.length) return EmergencyOutcome.allSucceeded;
  if (bad == 0) return EmergencyOutcome.awaitingUser;
  if (ok == 0 && waiting == 0) return EmergencyOutcome.failed;
  return EmergencyOutcome.partial;
}

class EmergencyConfig {
  const EmergencyConfig({
    this.crashCountdownSec = 30,
    this.sosCountdownSec = 5,
    this.callPrimaryContact = true,
    this.messageTemplate = defaultTemplateAr,
    this.locale = 'ar',
    this.profileLine,
    this.smsRetries = 2,
    this.smsRetryDelay = const Duration(seconds: 20),
  });

  final int crashCountdownSec;
  final int sosCountdownSec;

  /// Extra automatic attempts for contacts whose SMS failed (e.g. no signal
  /// right after a crash), spaced by [smsRetryDelay]. Runs after the call.
  final int smsRetries;
  final Duration smsRetryDelay;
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
    required this.outcome,
  });

  final EmergencyTrigger trigger;
  final DateTime startedAt;
  final DateTime endedAt;
  final EmergencyPhase phase;
  final List<ContactResult> results;
  final LocationFix? location;
  final bool cancelledByUser;
  final EmergencyOutcome outcome;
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
  bool _finished = false;
  // Bumped on every reset: a dispatch or SMS result from an earlier run
  // (cancelled, then dismissed) must never act on a new one.
  int _run = 0;
  String? _message;
  bool _noContacts = false;
  bool _callRequired = false;
  EmergencyOutcome? _outcome;

  EmergencyPhase get phase => _phase;

  /// Result of the finished workflow (null while running or idle).
  EmergencyOutcome? get outcome => _outcome;

  /// True when automatic SMS failed for some contacts and the messaging app
  /// was opened pre-filled for them (the user must still press Send).
  bool get smsFallbackOpened => _smsFallbackOpened;
  bool _smsFallbackOpened = false;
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
    // Stop at once, also mid-dispatch: no call, no retry, no messaging app
    // after this. Messages already handed to the radio cannot be recalled;
    // their real result still updates the list when it comes.
    _finish(cancelled: true);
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
    _run++;
    _timer?.cancel();
    _phase = EmergencyPhase.idle;
    _trigger = null;
    _remaining = 0;
    _location = null;
    _results = const [];
    _smsFallbackOpened = false;
    _cancelRequested = false;
    _finished = false;
    _message = null;
    _noContacts = false;
    _callRequired = false;
    _outcome = null;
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
    final run = _run;
    // True when this run must stop here: replaced by a newer run, or cancelled.
    bool stop() {
      if (run != _run) return true;
      if (_cancelRequested) {
        _finish(cancelled: true);
        return true;
      }
      return false;
    }

    if (stop()) return;
    _phase = EmergencyPhase.locating;
    notifyListeners();

    final contacts = [...await contactsLoader()]..sort((a, b) => a.priority.compareTo(b.priority));
    if (stop()) return;
    _results = contacts.map((c) => ContactResult(contact: c)).toList();
    _callRequired = config.callPrimaryContact && _results.isNotEmpty;
    if (_callRequired) {
      _results[0] = _results[0].copyWith(call: ActionStatus.pending);
    }
    _noContacts = contacts.isEmpty;

    try {
      _location = await gateway.currentLocation(const Duration(seconds: 10));
    } catch (_) {
      _location = null;
    }
    if (stop()) return;

    _message = buildMessage(_location);
    _phase = EmergencyPhase.notifying;
    notifyListeners();

    final auto = contacts.isNotEmpty && await gateway.canSendSmsAutomatically();
    if (stop()) return;
    Future<void>? smsInFlight;
    if (contacts.isNotEmpty) {
      if (auto) {
        // All contacts at once, and the call does not wait for the radio's
        // "sent" reports (up to 30 s per line).
        smsInFlight = _sendSmsTo([for (var i = 0; i < _results.length; i++) i]);
      } else {
        // Automatic sending is impossible (permission not granted): the
        // messaging app is the only option left.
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
    if (stop()) return;

    if (config.callPrimaryContact && contacts.isNotEmpty) {
      _phase = EmergencyPhase.calling;
      _results = [..._results]..[0] = _results[0].copyWith(call: ActionStatus.inProgress);
      notifyListeners();
      ActionStatus st;
      try {
        final autoCall = await gateway.canCallAutomatically();
        if (stop()) return;
        st = autoCall ? await gateway.placeCall(contacts.first.phone) : await gateway.openDialer(contacts.first.phone);
      } catch (_) {
        st = ActionStatus.failed;
      }
      if (run != _run) return;
      _results = [..._results]..[0] = _results[0].copyWith(call: st);
      notifyListeners();
    }
    if (smsInFlight != null) await smsInFlight;
    if (stop()) return;

    if (auto) {
      // Automatic retries: the driver may be unable to act.
      for (var attempt = 0; attempt < config.smsRetries; attempt++) {
        final failed = [
          for (var i = 0; i < _results.length; i++)
            if (_results[i].sms == ActionStatus.failed) i,
        ];
        if (failed.isEmpty || stop()) break;
        await Future<void>.delayed(config.smsRetryDelay);
        if (stop()) break;
        await _sendSmsTo(failed);
      }
      // Last resort, for a bystander or a conscious driver: open the
      // messaging app pre-filled for contacts still not reached. The
      // per-contact status stays failed/unavailable (honest outcome).
      final notSent = [
        for (var i = 0; i < _results.length; i++)
          if (_results[i].sms == ActionStatus.failed || _results[i].sms == ActionStatus.unavailable) i,
      ];
      if (notSent.isNotEmpty && !stop()) {
        ActionStatus st;
        try {
          st = await gateway.composeSms([for (final i in notSent) _results[i].contact.phone], _message!);
        } catch (_) {
          st = ActionStatus.failed;
        }
        _smsFallbackOpened = st == ActionStatus.needsUser;
        notifyListeners();
      }
    }
    if (stop()) return;
    _outcome = computeOutcome(results: _results, cancelled: false, callRequired: _callRequired);
    _phase = EmergencyPhase.completed;
    notifyListeners();
    _finish(cancelled: false);
  }

  /// Sends the SMS to the given contacts concurrently and records each result.
  Future<void> _sendSmsTo(List<int> idx) async {
    final run = _run;
    _results = [
      for (var i = 0; i < _results.length; i++)
        idx.contains(i) ? _results[i].copyWith(sms: ActionStatus.inProgress) : _results[i],
    ];
    notifyListeners();
    await Future.wait([
      for (final i in idx)
        () async {
          ActionStatus st;
          try {
            st = await gateway.sendSms(_results[i].contact.phone, _message!);
          } catch (_) {
            st = ActionStatus.failed;
          }
          if (run != _run || _disposed) return;
          _results = [..._results]..[i] = _results[i].copyWith(sms: st);
          notifyListeners();
        }(),
    ]);
  }

  void _finish({required bool cancelled}) {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    if (cancelled) {
      // Actions not started yet are marked skipped (never left "pending").
      // A message already with the radio keeps "in progress" until its real
      // result arrives, since it may still be delivered.
      _results = [
        for (final r in _results)
          r.copyWith(
            sms: r.sms == ActionStatus.pending ? ActionStatus.skipped : r.sms,
            call: r.call == ActionStatus.pending || r.call == ActionStatus.inProgress ? ActionStatus.skipped : r.call,
          ),
      ];
      _outcome = EmergencyOutcome.cancelled;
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
      outcome: _outcome ?? EmergencyOutcome.cancelled,
    ));
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
