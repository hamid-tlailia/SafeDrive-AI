// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'SafeDrive AI';

  @override
  String get tagline => 'Your smart companion\nfor safe driving';

  @override
  String get navHome => 'Home';

  @override
  String get navTrips => 'Trips';

  @override
  String get navSettings => 'Settings';

  @override
  String get dashDrivingNow => 'You are driving';

  @override
  String get dashSafeDriving => 'Driving safely';

  @override
  String get dashNotDriving => 'No active trip';

  @override
  String get dashWaitingDrive => 'Waiting for driving';

  @override
  String get dashDetecting => 'Confirming driving…';

  @override
  String get dashAttentionLow => 'Watch the road';

  @override
  String get dashStopped => 'Paused';

  @override
  String get tileSos => 'SOS';

  @override
  String get tileSosReady => 'Ready';

  @override
  String get tileSosNoContacts => 'Add contact';

  @override
  String get tileLocation => 'Location';

  @override
  String get tileLocationFixed => 'Fixed';

  @override
  String get tileLocationUnavailable => 'Unavailable';

  @override
  String get tileMonitoring => 'Driver monitoring';

  @override
  String get tileMonitoringActive => 'Active';

  @override
  String get tileMonitoringOff => 'Off';

  @override
  String get tileMonitoringNoFace => 'No face';

  @override
  String get startMonitoring => 'Start monitoring';

  @override
  String get stopMonitoring => 'Stop monitoring';

  @override
  String get autoDetectOn => 'Automatic driving detection is on';

  @override
  String get autoDetectOff => 'Auto-detection off — start manually';

  @override
  String get monTitle => 'Driver monitoring';

  @override
  String get monAttentionGood => 'Attention good';

  @override
  String get monAttentionModerate => 'Attention moderate';

  @override
  String get monAttentionLow => 'Attention low';

  @override
  String get monCalibrating => 'Calibrating…';

  @override
  String get monTrackingUnavailable => 'Tracking unavailable';

  @override
  String get monNoFace => 'No face detected';

  @override
  String get monNoFaceHint => 'Mount the phone so your whole face is visible';

  @override
  String get monLowQuality => 'Low tracking quality';

  @override
  String get monLowQualityHint => 'Poor lighting or face too far / turned';

  @override
  String get monCameraOff => 'Camera is off';

  @override
  String get monCameraOffHint => 'Start monitoring to turn on the front camera';

  @override
  String get monCameraError => 'Could not start the camera';

  @override
  String get monCameraPermission =>
      'Camera permission is required for attention monitoring';

  @override
  String get monGrantPermission => 'Grant permission';

  @override
  String get monHeadPosition => 'Head position';

  @override
  String get monHeadStable => 'Stable';

  @override
  String get monHeadDown => 'Down';

  @override
  String get monHeadAway => 'Turned';

  @override
  String get monBlinkRate => 'Blink rate';

  @override
  String monPerMinute(String n) {
    return '$n/min';
  }

  @override
  String get monEyeOpen => 'Eye openness';

  @override
  String get monContinuous => 'Drowsiness signs are\nanalysed continuously';

  @override
  String get monLocalOnly =>
      'Processed on your device only — no images are stored';

  @override
  String get monPerclos => 'PERCLOS';

  @override
  String get monYawns => 'Yawns';

  @override
  String get monNods => 'Head nods';

  @override
  String get earlyTitle => 'Early drowsiness warning';

  @override
  String get earlySubtitle => 'You may be showing signs of drowsiness';

  @override
  String get earlyAdvice => 'Take a short break\nin a safe place';

  @override
  String get earlyOk => 'OK';

  @override
  String get earlyIgnore => 'Ignore';

  @override
  String earlyIgnoreIn(int n) {
    return 'Ignore ($n s)';
  }

  @override
  String get criticalTitle => 'High danger!';

  @override
  String get criticalStopNow => 'Please stop now';

  @override
  String get criticalStopButton => 'Stop now';

  @override
  String criticalWillCall(int n) {
    return 'Emergency contacts will be alerted\nif you don\'t respond within $n s';
  }

  @override
  String get reasonProlongedClosure => 'Prolonged eye closure detected';

  @override
  String get reasonPerclos => 'Repeated eye closure detected';

  @override
  String get reasonYawning => 'Repeated yawning';

  @override
  String get reasonNodding => 'Repeated head nodding';

  @override
  String get reasonHeadDown => 'Head down for too long';

  @override
  String get reasonDistraction => 'Looking away from the road';

  @override
  String get reasonCombined => 'Several drowsiness signs at once';

  @override
  String get crashTitle => 'Possible crash detected!';

  @override
  String get crashAreYouOk => 'Are you OK?';

  @override
  String get crashImOk => 'I\'m OK';

  @override
  String get crashHelp => 'Request help';

  @override
  String crashWillCall(int n) {
    return 'Emergency contacts will be alerted\nif you don\'t respond within $n s';
  }

  @override
  String get sosTitle => 'Emergency assistance';

  @override
  String sosCountdown(int n) {
    return 'Sending starts in $n s';
  }

  @override
  String get sosLocating => 'Getting your location…';

  @override
  String get sosSending =>
      'Sending your location\nand alerting emergency contacts…';

  @override
  String get sosCalling => 'Calling primary emergency contact…';

  @override
  String get sosCompleted => 'Emergency workflow finished';

  @override
  String get sosCancelled => 'Operation cancelled';

  @override
  String get sosNoContacts => 'No emergency contacts. Add one in Settings.';

  @override
  String get sosStepLocation => 'Send location';

  @override
  String get sosStepCall => 'Call emergency contact';

  @override
  String get sosStepNotify => 'Notify contacts';

  @override
  String get sosCancel => 'Cancel operation';

  @override
  String get sosClose => 'Close';

  @override
  String sosCallNumber(String n) {
    return 'Call $n';
  }

  @override
  String get sosStart => 'Request help (SOS)';

  @override
  String get sosLocationUnavailable => 'Location unavailable';

  @override
  String sosAccuracy(int m) {
    return 'Accuracy ±$m m';
  }

  @override
  String get sosLastKnown => 'Last known location';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusInProgress => 'In progress';

  @override
  String get statusSuccess => 'Done';

  @override
  String get statusFailed => 'Failed';

  @override
  String get statusUnavailable => 'Unavailable';

  @override
  String get statusNeedsUser => 'Needs your confirmation';

  @override
  String get statusSkipped => 'Skipped';

  @override
  String sosSmsTo(String name) {
    return 'SMS to $name';
  }

  @override
  String sosCallTo(String name) {
    return 'Call to $name';
  }

  @override
  String get sosSentNote => 'Messages already sent cannot be recalled.';

  @override
  String get tripTitle => 'Trip details';

  @override
  String get tripsTitle => 'Trip history';

  @override
  String get tripsEmpty => 'No trips recorded yet';

  @override
  String get tripDistance => 'Distance';

  @override
  String get tripDuration => 'Duration';

  @override
  String tripKm(String v) {
    return '$v km';
  }

  @override
  String tripHoursMinutes(int h, int m) {
    return '$h h $m min';
  }

  @override
  String tripMinutes(int m) {
    return '$m min';
  }

  @override
  String get tripAttention => 'Attention level';

  @override
  String get tripExcellent => 'Excellent';

  @override
  String get tripGood => 'Good';

  @override
  String get tripFair => 'Fair';

  @override
  String get tripPoor => 'Poor';

  @override
  String get tripNoData => 'No data';

  @override
  String get tripDrowsinessIndex => 'Drowsiness index during trip';

  @override
  String get legendNormal => 'Normal';

  @override
  String get legendWarning => 'Warning';

  @override
  String get legendDanger => 'Danger';

  @override
  String get tripAvgSpeed => 'Average speed';

  @override
  String get tripMaxSpeed => 'Max speed';

  @override
  String tripKmh(String v) {
    return '$v km/h';
  }

  @override
  String get tripSafetySummary => 'Safety summary';

  @override
  String get tripEarlyWarnings => 'Early warnings';

  @override
  String get tripCriticalWarnings => 'Critical warnings';

  @override
  String get tripCrashCandidates => 'Crash candidates';

  @override
  String get tripEmergencies => 'Emergencies';

  @override
  String get tripRoute => 'Trip route';

  @override
  String get tripNoRoute =>
      'Route not stored (disabled in privacy or no GPS signal)';

  @override
  String get tripDelete => 'Delete trip';

  @override
  String get tripDeleteConfirm => 'Permanently delete this trip?';

  @override
  String get tripFilterDate => 'Filter by date';

  @override
  String get tripFilterClear => 'Clear filter';

  @override
  String get tripInProgress => 'In progress';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get save => 'Save';

  @override
  String get edit => 'Edit';

  @override
  String get add => 'Add';

  @override
  String get close => 'Close';

  @override
  String get notAvailable => 'N/A';

  @override
  String get settingsTitle => 'Settings';

  @override
  String settingsVersion(String v) {
    return 'Version $v';
  }

  @override
  String get setContacts => 'Emergency contacts';

  @override
  String setContactsCount(int n) {
    return '($n contacts)';
  }

  @override
  String get setEmergency => 'Emergency settings';

  @override
  String get setAlerts => 'Alert settings';

  @override
  String get setCamera => 'Camera & vision';

  @override
  String get setPrivacy => 'Privacy & security';

  @override
  String get setTrips => 'Trip history';

  @override
  String get setGeneral => 'General';

  @override
  String get setAbout => 'About';

  @override
  String get setShare => 'Share app';

  @override
  String get shareText => 'SafeDrive AI — on-device driving safety assistant.';

  @override
  String get contactsTitle => 'Emergency contacts';

  @override
  String get contactsEmpty => 'No contacts added yet';

  @override
  String get contactAdd => 'Add contact';

  @override
  String get contactEdit => 'Edit contact';

  @override
  String get contactName => 'Name';

  @override
  String get contactPhone => 'Phone (with country code, e.g. +974)';

  @override
  String get contactRelation => 'Relation (optional)';

  @override
  String contactPriority(int n) {
    return 'Priority $n';
  }

  @override
  String get contactPrimary => 'Primary — called first';

  @override
  String get contactInvalidName => 'Enter a valid name (up to 60 characters)';

  @override
  String get contactInvalidPhone => 'Invalid number';

  @override
  String get contactMax => 'Maximum 5 contacts';

  @override
  String contactDeleteConfirm(String name) {
    return 'Delete $name?';
  }

  @override
  String get contactMoveUp => 'Raise priority';

  @override
  String get emgMessage => 'Emergency message';

  @override
  String get emgMessageHint => 'Location and time are appended automatically';

  @override
  String get emgCrashCountdown => 'Crash confirmation timeout';

  @override
  String get emgSosCountdown => 'Manual SOS cancel window';

  @override
  String emgSeconds(int n) {
    return '$n s';
  }

  @override
  String get emgCallPrimary => 'Automatically call primary contact';

  @override
  String get emgCriticalToSos => 'Start emergency if a danger alert is ignored';

  @override
  String get emgNumber => 'Local emergency number';

  @override
  String get emgNumberHint =>
      'Qatar: 999. Calling it always requires your confirmation.';

  @override
  String get emgCrashDetection => 'Crash detection';

  @override
  String get emgSmsPermission => 'SMS permission';

  @override
  String get emgCallPermission => 'Phone call permission';

  @override
  String get emgHistory => 'Emergency history';

  @override
  String get emgHistoryEmpty => 'No emergency events recorded';

  @override
  String get emgTest => 'Safe test (nothing is sent)';

  @override
  String get emgTestResult => 'Message that would be sent:';

  @override
  String get triggerManual => 'Manual';

  @override
  String get triggerCrash => 'Possible crash';

  @override
  String get triggerCritical => 'Danger alert';

  @override
  String get outcomeCancelled => 'Cancelled';

  @override
  String get outcomeCompleted => 'Completed';

  @override
  String get alSound => 'Alert sounds';

  @override
  String get alVolume => 'Volume';

  @override
  String get alVibration => 'Vibration';

  @override
  String get alSensitivity => 'Drowsiness sensitivity';

  @override
  String get sensLow => 'Low';

  @override
  String get sensNormal => 'Normal';

  @override
  String get sensHigh => 'High';

  @override
  String get alSensitivityHint =>
      'High sensitivity warns earlier but may raise more false alerts';

  @override
  String get alTest => 'Test alert sound';

  @override
  String get alThresholds => 'Current thresholds';

  @override
  String get alClosureEarly => 'Eye closure (warning)';

  @override
  String get alClosureCritical => 'Eye closure (danger)';

  @override
  String alMs(int n) {
    return '$n ms';
  }

  @override
  String get camPermission => 'Camera permission';

  @override
  String get camLens => 'Camera in use';

  @override
  String get camFront => 'Front';

  @override
  String get camBack => 'Back';

  @override
  String get camExternal => 'External camera';

  @override
  String get camExternalInfo =>
      'External camera support (USB UVC / Wi-Fi) is not available yet. The architecture allows adding it later; the front camera is the primary solution.';

  @override
  String get camAutoStart =>
      'Start monitoring automatically when driving is detected';

  @override
  String get camKeepScreen => 'Keep screen on while monitoring';

  @override
  String camDetectedCameras(int n) {
    return 'Cameras available: $n';
  }

  @override
  String get prLocal => 'Local processing';

  @override
  String get prLocalInfo =>
      'Face and eye analysis runs only on your device. No image or video is stored or uploaded.';

  @override
  String get prStoreRoute => 'Store trip routes';

  @override
  String get prStoreRouteHint => 'Stored locally only, to show the map';

  @override
  String get prMapTiles => 'Load maps from the internet';

  @override
  String get prMapTilesHint =>
      'Loading map tiles reveals your approximate area to the map server (OpenStreetMap)';

  @override
  String get prRetention => 'Keep trips for';

  @override
  String prDays(int n) {
    return '$n days';
  }

  @override
  String get prDeleteTrips => 'Delete all trips';

  @override
  String get prDeleteTripsConfirm =>
      'All trips and events will be permanently deleted. Continue?';

  @override
  String get prDeleteEmergency => 'Delete emergency history';

  @override
  String get prPermissions => 'Manage permissions';

  @override
  String get prOpenSystemSettings => 'Open system settings';

  @override
  String get prDeleted => 'Deleted';

  @override
  String get permCamera => 'Camera';

  @override
  String get permLocation => 'Location';

  @override
  String get permActivity => 'Physical activity';

  @override
  String get permSms => 'SMS';

  @override
  String get permPhone => 'Phone';

  @override
  String get permNotifications => 'Notifications';

  @override
  String get permGranted => 'Granted';

  @override
  String get permDenied => 'Denied';

  @override
  String get permPermanentlyDenied => 'Permanently denied';

  @override
  String get genLanguage => 'Language';

  @override
  String get genArabic => 'العربية';

  @override
  String get genEnglish => 'English';

  @override
  String get genTheme => 'Theme';

  @override
  String get genThemeNavy => 'Dark navy';

  @override
  String get genThemeBlack => 'Black (AMOLED)';

  @override
  String get genAutoDetect => 'Automatic driving detection';

  @override
  String get aboutText =>
      'SafeDrive AI is an on-device driving safety assistant. It does not replace attentive, responsible driving and is not a medical device or certified crash-detection system. Do not drive when tired, and never hold your phone while driving.';

  @override
  String get aboutLicenses => 'Licenses';

  @override
  String get notifDrivingTitle => 'Looks like you started driving';

  @override
  String get notifDrivingBody => 'Tap to start attention monitoring';

  @override
  String get errGeneric => 'An unexpected error occurred';

  @override
  String get thermalWarning =>
      'Phone is hot — the camera may stop. Keep it out of direct sun.';

  @override
  String get batteryLow => 'Battery low — connect a charger';

  @override
  String get gpsUnavailable => 'GPS signal unavailable';

  @override
  String get sensorsUnavailable => 'Motion sensors unavailable';

  @override
  String get reasonRepeatedClosures =>
      'Repeated eye closures in the last minutes';

  @override
  String get monStationaryPaused =>
      'Vehicle stopped: instant eye-closure alarm paused; fatigue signs are still recorded';

  @override
  String get contactPickFromPhone => 'Choose from phone contacts';

  @override
  String get contactPickNone => 'No contact selected';

  @override
  String get navProfile => 'Profile';

  @override
  String get profileTitle => 'Profile';

  @override
  String get onbWelcome => 'Welcome to SafeDrive AI';

  @override
  String get onbSubtitle =>
      'Enter your basic information. It is stored encrypted on this device only and you can edit it later.';

  @override
  String get onbStart => 'Get started';

  @override
  String get profName => 'Full name';

  @override
  String get profBirthYear => 'Year of birth (optional)';

  @override
  String get profBloodType => 'Blood type (optional)';

  @override
  String get profVehicle => 'Car or plate number (optional)';

  @override
  String get profNotes => 'Medical notes for emergencies (optional)';

  @override
  String get profShareInSos => 'Include this information in emergency messages';

  @override
  String get profShareInSosHint =>
      'Sent only to your emergency contacts when help is requested';

  @override
  String get profEdit => 'Edit information';

  @override
  String get profDelete => 'Delete profile';

  @override
  String get profDeleteConfirm =>
      'Your personal information will be deleted from this device.';

  @override
  String get profInvalidYear => 'Invalid year';

  @override
  String get profInvalidText => 'Invalid or too long';

  @override
  String get profNotSet => 'Not set';

  @override
  String get profAge => 'Age';

  @override
  String get profSaved => 'Saved';

  @override
  String get profPrivacyNote =>
      'Your information is never sent to any server. It stays on this device.';

  @override
  String get genThemeAuto => 'Automatic (follow phone)';

  @override
  String get genThemeLight => 'Light';

  @override
  String get drvIdle => 'Not active';

  @override
  String get drvVerifying => 'Checking for a vehicle';

  @override
  String get drvConfirmed => 'Driving confirmed';

  @override
  String get drvManual => 'Manual trip';

  @override
  String get drvStopped => 'Temporary stop';

  @override
  String get drvEnded => 'Trip ended';

  @override
  String drvProgress(Object p) {
    return 'Verifying $p%';
  }

  @override
  String get drvEvidenceLow => 'Evidence: weak';

  @override
  String get drvEvidenceMedium => 'Evidence: medium';

  @override
  String get drvEvidenceHigh => 'Evidence: strong';

  @override
  String get drvWaitingSpeed => 'Waiting for reliable GPS speed';

  @override
  String get drvBlockedFoot => 'Walking or cycling detected';

  @override
  String get drvSessionContinues => 'Trip continues';

  @override
  String get monCamStarting => 'Starting';

  @override
  String get monCamActive => 'Camera on';

  @override
  String get tileFaceNoTrip => 'Face seen · no trip';

  @override
  String get monAlertsNeedTrip =>
      'Drowsiness alerts work only during a confirmed trip.';

  @override
  String get smsAccepted => 'Accepted by the phone';

  @override
  String get smsNeedsUser => 'Press send in Messages';

  @override
  String get callInitiated => 'Call started (not answered)';

  @override
  String get callDialer => 'Dialer opened: press call';

  @override
  String get outcomeAllOk => 'All required actions completed';

  @override
  String get outcomePartial => 'Only partially completed';

  @override
  String get outcomeFailed => 'Emergency actions failed';

  @override
  String get outcomeNoContacts => 'Nothing sent: no emergency contacts';

  @override
  String get outcomeAwaitingUser => 'Waiting for you to finish sending';

  @override
  String get statusPartial => 'Partial';

  @override
  String get sosCallNote => 'A started call does not mean anyone answered.';

  @override
  String get smsFallbackOpened =>
      'Automatic sending failed. The messaging app is open with the message ready: press Send.';

  @override
  String get smsNotAllowed =>
      'Automatic emergency SMS is not allowed. Tap to allow sending SMS.';

  @override
  String get tileSosNoSms => 'SMS not allowed';

  @override
  String get drivePromptTitle => 'Looks like you\'re driving';

  @override
  String get drivePromptText => 'Turn on attention tracking?';

  @override
  String get drivePromptYes => 'Yes, turn on';

  @override
  String get drivePromptNo => 'Not now';

  @override
  String get askOnDrivingTitle => 'Ask me when driving is detected';

  @override
  String get askOnDrivingHint =>
      'An on-screen message asks whether to turn on attention tracking';

  @override
  String get permIntroTitle => 'Permissions';

  @override
  String get permIntroText =>
      'SafeDrive needs these permissions to work fully. Turn on what you want now; you can change them later in Settings > Privacy.';

  @override
  String get permWhyCamera =>
      'Watches your eyes to warn you when drowsy. Images never leave the phone.';

  @override
  String get permWhyLocation =>
      'Detects driving and sends your location in an emergency SMS.';

  @override
  String get permWhyActivity =>
      'Knows you\'re in a vehicle without turning on the camera.';

  @override
  String get permWhyNotifications =>
      'For alerts and to ask you when driving is detected.';

  @override
  String get permWhySms =>
      'Sends the emergency SMS to your contacts automatically.';

  @override
  String get permWhyPhone => 'Calls emergency services when needed.';

  @override
  String get permEnable => 'Enable';

  @override
  String get permContinue => 'Continue';

  @override
  String get permAllGranted => 'All permissions are on';

  @override
  String get permOverlay => 'Display over other apps';

  @override
  String get permWhyOverlay =>
      'So the \"Turn on tracking?\" question appears as a small window over any app when driving is detected, even when the app is closed.';

  @override
  String get endSessionTitle => 'End monitoring?';

  @override
  String get endSessionText =>
      'Attention tracking stops and the current trip ends.';

  @override
  String get endSessionConfirm => 'End';

  @override
  String get ringTapToStart => 'Tap to start';

  @override
  String get ringTapToEnd => 'Tap to end';

  @override
  String get permMissingTitle => 'Some permissions are off';

  @override
  String get permMissingText =>
      'For SafeDrive AI to work fully (drowsiness detection in the background, alerts, emergency messages), turn on:';

  @override
  String get permLater => 'Later';
}
