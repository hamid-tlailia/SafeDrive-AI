// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'SafeDrive AI';

  @override
  String get tagline => 'رفيقك الذكي\nلقيادة آمنة';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navTrips => 'الرحلات';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get dashDrivingNow => 'أنت تقود الآن';

  @override
  String get dashSafeDriving => 'بقيادة آمنة';

  @override
  String get dashNotDriving => 'لا توجد رحلة نشطة';

  @override
  String get dashWaitingDrive => 'بانتظار بدء القيادة';

  @override
  String get dashDetecting => 'جارٍ التحقق من القيادة…';

  @override
  String get dashAttentionLow => 'انتبه للطريق';

  @override
  String get dashStopped => 'متوقف مؤقتاً';

  @override
  String get tileSos => 'SOS';

  @override
  String get tileSosReady => 'جاهز';

  @override
  String get tileSosNoContacts => 'أضف جهة';

  @override
  String get tileLocation => 'الموقع';

  @override
  String get tileLocationFixed => 'محدد';

  @override
  String get tileLocationUnavailable => 'غير متاح';

  @override
  String get tileMonitoring => 'مراقبة السائق';

  @override
  String get tileMonitoringActive => 'نشطة';

  @override
  String get tileMonitoringOff => 'متوقفة';

  @override
  String get tileMonitoringNoFace => 'لا وجه';

  @override
  String get startMonitoring => 'بدء المراقبة';

  @override
  String get stopMonitoring => 'إيقاف المراقبة';

  @override
  String get autoDetectOn => 'الاكتشاف التلقائي للقيادة مفعّل';

  @override
  String get autoDetectOff => 'الاكتشاف التلقائي متوقف — ابدأ يدوياً';

  @override
  String get monTitle => 'مراقبة السائق';

  @override
  String get monAttentionGood => 'الانتباه جيد';

  @override
  String get monAttentionModerate => 'الانتباه متوسط';

  @override
  String get monAttentionLow => 'الانتباه منخفض';

  @override
  String get monCalibrating => 'جارٍ المعايرة…';

  @override
  String get monTrackingUnavailable => 'التتبع غير متاح';

  @override
  String get monNoFace => 'لم يتم اكتشاف الوجه';

  @override
  String get monNoFaceHint => 'ضع الهاتف أمامك بحيث يظهر وجهك كاملاً';

  @override
  String get monLowQuality => 'جودة التتبع منخفضة';

  @override
  String get monLowQualityHint => 'الإضاءة ضعيفة أو الوجه بعيد/مائل';

  @override
  String get monCameraOff => 'الكاميرا غير مفعّلة';

  @override
  String get monCameraOffHint => 'ابدأ المراقبة لتشغيل الكاميرا الأمامية';

  @override
  String get monCameraError => 'تعذّر تشغيل الكاميرا';

  @override
  String get monCameraPermission => 'يلزم إذن الكاميرا لمراقبة الانتباه';

  @override
  String get monGrantPermission => 'منح الإذن';

  @override
  String get monHeadPosition => 'وضع الرأس';

  @override
  String get monHeadStable => 'مستقر';

  @override
  String get monHeadDown => 'منخفض';

  @override
  String get monHeadAway => 'ملتفت';

  @override
  String get monBlinkRate => 'معدل الرمش';

  @override
  String monPerMinute(String n) {
    return '$n/دقيقة';
  }

  @override
  String get monEyeOpen => 'فتح العين';

  @override
  String get monContinuous => 'يتم تحليل علامات النعاس\nبشكل مستمر';

  @override
  String get monLocalOnly => 'المعالجة على جهازك فقط — لا يتم حفظ أي صور';

  @override
  String get monPerclos => 'PERCLOS';

  @override
  String get monYawns => 'التثاؤب';

  @override
  String get monNods => 'إيماءات الرأس';

  @override
  String get earlyTitle => 'تنبيه النعاس المبكر';

  @override
  String get earlySubtitle => 'قد تظهر عليك علامات النعاس';

  @override
  String get earlyAdvice => 'خذ استراحة قصيرة\nفي مكان آمن';

  @override
  String get earlyOk => 'حسناً';

  @override
  String get earlyIgnore => 'تجاهل';

  @override
  String earlyIgnoreIn(int n) {
    return 'تجاهل ($n ثوانٍ)';
  }

  @override
  String get criticalTitle => 'خطر مرتفع!';

  @override
  String get criticalStopNow => 'يرجى التوقف فوراً';

  @override
  String get criticalStopButton => 'توقف الآن';

  @override
  String criticalWillCall(int n) {
    return 'سيتم الاتصال بالطوارئ\nإذا لم تستجب خلال $n ثانية';
  }

  @override
  String get reasonProlongedClosure => 'تم اكتشاف إغلاق مطوّل للعين';

  @override
  String get reasonPerclos => 'تم اكتشاف إغلاق متكرر للعين';

  @override
  String get reasonYawning => 'تثاؤب متكرر';

  @override
  String get reasonNodding => 'إيماءات متكررة للرأس';

  @override
  String get reasonHeadDown => 'الرأس منخفض لفترة طويلة';

  @override
  String get reasonDistraction => 'النظر بعيداً عن الطريق';

  @override
  String get reasonCombined => 'عدة علامات نعاس في الوقت نفسه';

  @override
  String get crashTitle => 'تم اكتشاف حادث محتمل!';

  @override
  String get crashAreYouOk => 'هل أنت بخير؟';

  @override
  String get crashImOk => 'أنا بخير';

  @override
  String get crashHelp => 'طلب المساعدة';

  @override
  String crashWillCall(int n) {
    return 'سيتم الاتصال بالطوارئ\nإذا لم تستجب خلال $n ثانية';
  }

  @override
  String get sosTitle => 'الاتصال بالطوارئ';

  @override
  String sosCountdown(int n) {
    return 'سيبدأ الإرسال خلال $n ثوانٍ';
  }

  @override
  String get sosLocating => 'جارٍ تحديد موقعك…';

  @override
  String get sosSending => 'جارٍ إرسال موقعك\nوالاتصال بجهات الطوارئ…';

  @override
  String get sosCalling => 'جارٍ الاتصال بجهة الطوارئ الرئيسية…';

  @override
  String get sosCompleted => 'اكتملت عملية الطوارئ';

  @override
  String get sosCancelled => 'تم إلغاء العملية';

  @override
  String get sosNoContacts =>
      'لا توجد جهات اتصال للطوارئ. أضف جهة من الإعدادات.';

  @override
  String get sosStepLocation => 'إرسال الموقع الجغرافي';

  @override
  String get sosStepCall => 'الاتصال بجهة الطوارئ';

  @override
  String get sosStepNotify => 'إشعار جهات الاتصال';

  @override
  String get sosCancel => 'إلغاء العملية';

  @override
  String get sosClose => 'إغلاق';

  @override
  String sosCallNumber(String n) {
    return 'اتصل بـ $n';
  }

  @override
  String get sosStart => 'طلب المساعدة (SOS)';

  @override
  String get sosLocationUnavailable => 'الموقع غير متاح';

  @override
  String sosAccuracy(int m) {
    return 'الدقة ±$m م';
  }

  @override
  String get sosLastKnown => 'آخر موقع معروف';

  @override
  String get statusPending => 'قيد الانتظار';

  @override
  String get statusInProgress => 'جارٍ التنفيذ';

  @override
  String get statusSuccess => 'تم';

  @override
  String get statusFailed => 'فشل';

  @override
  String get statusUnavailable => 'غير متاح';

  @override
  String get statusNeedsUser => 'بانتظار تأكيدك';

  @override
  String get statusSkipped => 'تم التخطي';

  @override
  String sosSmsTo(String name) {
    return 'رسالة إلى $name';
  }

  @override
  String sosCallTo(String name) {
    return 'مكالمة إلى $name';
  }

  @override
  String get sosSentNote => 'الرسائل المُرسلة لا يمكن استرجاعها بعد الإلغاء.';

  @override
  String get tripTitle => 'تفاصيل الرحلة';

  @override
  String get tripsTitle => 'سجل الرحلات';

  @override
  String get tripsEmpty => 'لا توجد رحلات مسجلة بعد';

  @override
  String get tripDistance => 'المسافة';

  @override
  String get tripDuration => 'المدة';

  @override
  String tripKm(String v) {
    return '$v كم';
  }

  @override
  String tripHoursMinutes(int h, int m) {
    return '$h ساعة $m دقيقة';
  }

  @override
  String tripMinutes(int m) {
    return '$m دقيقة';
  }

  @override
  String get tripAttention => 'مستوى الانتباه';

  @override
  String get tripExcellent => 'ممتاز';

  @override
  String get tripGood => 'جيد';

  @override
  String get tripFair => 'مقبول';

  @override
  String get tripPoor => 'ضعيف';

  @override
  String get tripNoData => 'لا توجد بيانات';

  @override
  String get tripDrowsinessIndex => 'مؤشر النعاس خلال الرحلة';

  @override
  String get legendNormal => 'طبيعي';

  @override
  String get legendWarning => 'تحذير';

  @override
  String get legendDanger => 'خطر';

  @override
  String get tripAvgSpeed => 'متوسط السرعة';

  @override
  String get tripMaxSpeed => 'أقصى سرعة';

  @override
  String tripKmh(String v) {
    return '$v كم/س';
  }

  @override
  String get tripSafetySummary => 'ملخص السلامة';

  @override
  String get tripEarlyWarnings => 'تنبيهات مبكرة';

  @override
  String get tripCriticalWarnings => 'تنبيهات خطر';

  @override
  String get tripCrashCandidates => 'حوادث محتملة';

  @override
  String get tripEmergencies => 'حالات طوارئ';

  @override
  String get tripRoute => 'مسار الرحلة';

  @override
  String get tripNoRoute =>
      'لم يتم حفظ المسار (معطّل في الخصوصية أو لا توجد إشارة GPS)';

  @override
  String get tripDelete => 'حذف الرحلة';

  @override
  String get tripDeleteConfirm => 'هل تريد حذف هذه الرحلة نهائياً؟';

  @override
  String get tripFilterDate => 'تصفية حسب التاريخ';

  @override
  String get tripFilterClear => 'إلغاء التصفية';

  @override
  String get tripInProgress => 'جارية';

  @override
  String get cancel => 'إلغاء';

  @override
  String get delete => 'حذف';

  @override
  String get save => 'حفظ';

  @override
  String get edit => 'تعديل';

  @override
  String get add => 'إضافة';

  @override
  String get close => 'إغلاق';

  @override
  String get notAvailable => 'غير متاح';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String settingsVersion(String v) {
    return 'الإصدار $v';
  }

  @override
  String get setContacts => 'جهات الاتصال للطوارئ';

  @override
  String setContactsCount(int n) {
    return '($n جهات)';
  }

  @override
  String get setEmergency => 'إعدادات الطوارئ';

  @override
  String get setAlerts => 'إعدادات التنبيهات';

  @override
  String get setCamera => 'الكاميرا والرؤية';

  @override
  String get setPrivacy => 'الخصوصية والأمان';

  @override
  String get setTrips => 'سجل الرحلات';

  @override
  String get setGeneral => 'عام';

  @override
  String get setAbout => 'حول التطبيق';

  @override
  String get setShare => 'مشاركة التطبيق';

  @override
  String get shareText => 'SafeDrive AI — مساعد سلامة القيادة على جهازك.';

  @override
  String get contactsTitle => 'جهات الاتصال للطوارئ';

  @override
  String get contactsEmpty => 'لم تتم إضافة أي جهة اتصال بعد';

  @override
  String get contactAdd => 'إضافة جهة اتصال';

  @override
  String get contactEdit => 'تعديل جهة الاتصال';

  @override
  String get contactName => 'الاسم';

  @override
  String get contactPhone => 'رقم الهاتف (مع رمز الدولة مثل ‎+974)';

  @override
  String get contactRelation => 'صلة القرابة (اختياري)';

  @override
  String contactPriority(int n) {
    return 'الأولوية $n';
  }

  @override
  String get contactPrimary => 'الجهة الرئيسية — يتم الاتصال بها أولاً';

  @override
  String get contactInvalidName => 'أدخل اسماً صحيحاً (حتى 60 حرفاً)';

  @override
  String get contactInvalidPhone => 'رقم غير صالح';

  @override
  String get contactMax => 'الحد الأقصى 5 جهات';

  @override
  String contactDeleteConfirm(String name) {
    return 'حذف $name؟';
  }

  @override
  String get contactMoveUp => 'رفع الأولوية';

  @override
  String get emgMessage => 'نص رسالة الطوارئ';

  @override
  String get emgMessageHint => 'يُضاف الموقع والوقت تلقائياً';

  @override
  String get emgCrashCountdown => 'مهلة تأكيد الحادث';

  @override
  String get emgSosCountdown => 'مهلة إلغاء SOS اليدوي';

  @override
  String emgSeconds(int n) {
    return '$n ثانية';
  }

  @override
  String get emgCallPrimary => 'الاتصال تلقائياً بالجهة الرئيسية';

  @override
  String get emgCriticalToSos => 'بدء الطوارئ عند عدم الاستجابة لتنبيه الخطر';

  @override
  String get emgNumber => 'رقم الطوارئ المحلي';

  @override
  String get emgNumberHint => 'قطر: 999. يتطلب الاتصال به تأكيدك دائماً.';

  @override
  String get emgCrashDetection => 'كشف الحوادث';

  @override
  String get emgSmsPermission => 'إذن إرسال الرسائل';

  @override
  String get emgCallPermission => 'إذن إجراء المكالمات';

  @override
  String get emgHistory => 'سجل عمليات الطوارئ';

  @override
  String get emgHistoryEmpty => 'لا توجد عمليات طوارئ مسجلة';

  @override
  String get emgTest => 'اختبار آمن (بدون إرسال)';

  @override
  String get emgTestResult => 'الرسالة التي سيتم إرسالها:';

  @override
  String get triggerManual => 'يدوي';

  @override
  String get triggerCrash => 'حادث محتمل';

  @override
  String get triggerCritical => 'تنبيه خطر';

  @override
  String get outcomeCancelled => 'أُلغيت';

  @override
  String get outcomeCompleted => 'اكتملت';

  @override
  String get alSound => 'أصوات التنبيه';

  @override
  String get alVolume => 'مستوى الصوت';

  @override
  String get alVibration => 'الاهتزاز';

  @override
  String get alSensitivity => 'حساسية كشف النعاس';

  @override
  String get sensLow => 'منخفضة';

  @override
  String get sensNormal => 'عادية';

  @override
  String get sensHigh => 'عالية';

  @override
  String get alSensitivityHint =>
      'الحساسية العالية تنبّه أبكر لكنها قد تزيد التنبيهات الخاطئة';

  @override
  String get alTest => 'تجربة صوت التنبيه';

  @override
  String get alThresholds => 'العتبات الحالية';

  @override
  String get alClosureEarly => 'إغلاق العين (تحذير)';

  @override
  String get alClosureCritical => 'إغلاق العين (خطر)';

  @override
  String alMs(int n) {
    return '$n مللي ثانية';
  }

  @override
  String get camPermission => 'إذن الكاميرا';

  @override
  String get camLens => 'الكاميرا المستخدمة';

  @override
  String get camFront => 'الأمامية';

  @override
  String get camBack => 'الخلفية';

  @override
  String get camExternal => 'كاميرا خارجية';

  @override
  String get camExternalInfo =>
      'دعم الكاميرات الخارجية (USB UVC / Wi-Fi) غير متاح بعد. البنية جاهزة لإضافته لاحقاً، والكاميرا الأمامية هي الحل الأساسي.';

  @override
  String get camAutoStart => 'تشغيل المراقبة تلقائياً عند اكتشاف القيادة';

  @override
  String get camKeepScreen => 'إبقاء الشاشة مضاءة أثناء المراقبة';

  @override
  String camDetectedCameras(int n) {
    return 'الكاميرات المتاحة: $n';
  }

  @override
  String get prLocal => 'المعالجة المحلية';

  @override
  String get prLocalInfo =>
      'يتم تحليل الوجه والعينين على جهازك فقط. لا يتم حفظ أو رفع أي صورة أو فيديو.';

  @override
  String get prStoreRoute => 'حفظ مسار الرحلات';

  @override
  String get prStoreRouteHint => 'يُخزَّن محلياً فقط لعرض الخريطة';

  @override
  String get prMapTiles => 'تحميل الخرائط من الإنترنت';

  @override
  String get prMapTilesHint =>
      'تحميل صور الخريطة يكشف المنطقة التقريبية لخادم الخرائط (OpenStreetMap)';

  @override
  String get prRetention => 'الاحتفاظ بالرحلات';

  @override
  String prDays(int n) {
    return '$n يوماً';
  }

  @override
  String get prDeleteTrips => 'حذف كل الرحلات';

  @override
  String get prDeleteTripsConfirm =>
      'سيتم حذف كل الرحلات والأحداث نهائياً. متابعة؟';

  @override
  String get prDeleteEmergency => 'حذف سجل الطوارئ';

  @override
  String get prPermissions => 'إدارة الأذونات';

  @override
  String get prOpenSystemSettings => 'فتح إعدادات النظام';

  @override
  String get prDeleted => 'تم الحذف';

  @override
  String get permCamera => 'الكاميرا';

  @override
  String get permLocation => 'الموقع';

  @override
  String get permActivity => 'النشاط البدني';

  @override
  String get permSms => 'الرسائل';

  @override
  String get permPhone => 'الهاتف';

  @override
  String get permNotifications => 'الإشعارات';

  @override
  String get permGranted => 'ممنوح';

  @override
  String get permDenied => 'مرفوض';

  @override
  String get permPermanentlyDenied => 'مرفوض نهائياً';

  @override
  String get genLanguage => 'اللغة';

  @override
  String get genArabic => 'العربية';

  @override
  String get genEnglish => 'English';

  @override
  String get genTheme => 'المظهر';

  @override
  String get genThemeNavy => 'كحلي داكن';

  @override
  String get genThemeBlack => 'أسود (AMOLED)';

  @override
  String get genAutoDetect => 'الاكتشاف التلقائي للقيادة';

  @override
  String get aboutText =>
      'SafeDrive AI مساعد لسلامة القيادة يعمل على جهازك. لا يُغني عن الانتباه والقيادة المسؤولة، وليس جهازاً طبياً أو نظاماً معتمداً لكشف الحوادث. لا تقُد وأنت متعب، ولا تستخدم الهاتف باليد أثناء القيادة.';

  @override
  String get aboutLicenses => 'التراخيص';

  @override
  String get notifDrivingTitle => 'يبدو أنك بدأت القيادة';

  @override
  String get notifDrivingBody => 'اضغط لبدء مراقبة الانتباه';

  @override
  String get errGeneric => 'حدث خطأ غير متوقع';

  @override
  String get thermalWarning =>
      'الهاتف ساخن — قد تتوقف الكاميرا. أبعده عن أشعة الشمس.';

  @override
  String get batteryLow => 'البطارية منخفضة — صِل الشاحن';

  @override
  String get gpsUnavailable => 'إشارة GPS غير متاحة';

  @override
  String get sensorsUnavailable => 'حساسات الحركة غير متاحة';

  @override
  String get reasonRepeatedClosures => 'إغماض متكرر للعين خلال الدقائق الأخيرة';

  @override
  String get monStationaryPaused =>
      'السيارة متوقفة: تنبيه إغماض العين الفوري متوقف مؤقتاً، وتُسجَّل علامات التعب';

  @override
  String get contactPickFromPhone => 'اختيار من جهات الاتصال';

  @override
  String get contactPickNone => 'لم يتم اختيار جهة اتصال';

  @override
  String get navProfile => 'الملف الشخصي';

  @override
  String get profileTitle => 'الملف الشخصي';

  @override
  String get onbWelcome => 'مرحباً بك في SafeDrive AI';

  @override
  String get onbSubtitle =>
      'أدخل معلوماتك الأساسية. تُحفظ مشفّرة على جهازك فقط، ويمكنك تعديلها لاحقاً.';

  @override
  String get onbStart => 'ابدأ';

  @override
  String get profName => 'الاسم الكامل';

  @override
  String get profBirthYear => 'سنة الميلاد (اختياري)';

  @override
  String get profBloodType => 'فصيلة الدم (اختياري)';

  @override
  String get profVehicle => 'السيارة أو رقم اللوحة (اختياري)';

  @override
  String get profNotes => 'ملاحظات طبية للطوارئ (اختياري)';

  @override
  String get profShareInSos => 'إرفاق هذه المعلومات برسائل الطوارئ';

  @override
  String get profShareInSosHint =>
      'تُرسل فقط إلى جهات اتصال الطوارئ عند طلب المساعدة';

  @override
  String get profEdit => 'تعديل المعلومات';

  @override
  String get profDelete => 'حذف الملف الشخصي';

  @override
  String get profDeleteConfirm => 'سيتم حذف معلوماتك الشخصية من هذا الجهاز.';

  @override
  String get profInvalidYear => 'سنة غير صالحة';

  @override
  String get profInvalidText => 'نص غير صالح أو طويل جداً';

  @override
  String get profNotSet => 'غير محدد';

  @override
  String get profAge => 'العمر';

  @override
  String get profSaved => 'تم الحفظ';

  @override
  String get profPrivacyNote =>
      'لا تُرسل معلوماتك إلى أي خادم. تبقى على جهازك فقط.';

  @override
  String get genThemeAuto => 'تلقائي (حسب الهاتف)';

  @override
  String get genThemeLight => 'فاتح';

  @override
  String get drvIdle => 'غير نشط';

  @override
  String get drvVerifying => 'جارٍ التحقق من وجود مركبة';

  @override
  String get drvConfirmed => 'تم تأكيد القيادة';

  @override
  String get drvManual => 'رحلة يدوية';

  @override
  String get drvStopped => 'توقف مؤقت';

  @override
  String get drvEnded => 'انتهت الرحلة';

  @override
  String drvProgress(Object p) {
    return 'التحقق $p٪';
  }

  @override
  String get drvEvidenceLow => 'الأدلة: ضعيفة';

  @override
  String get drvEvidenceMedium => 'الأدلة: متوسطة';

  @override
  String get drvEvidenceHigh => 'الأدلة: قوية';

  @override
  String get drvWaitingSpeed => 'بانتظار سرعة GPS موثوقة';

  @override
  String get drvBlockedFoot => 'رُصد مشي أو دراجة';

  @override
  String get drvSessionContinues => 'الرحلة مستمرة';

  @override
  String get monCamStarting => 'جارٍ التشغيل';

  @override
  String get monCamActive => 'الكاميرا تعمل';

  @override
  String get tileFaceNoTrip => 'وجه مرصود · بلا رحلة';

  @override
  String get monAlertsNeedTrip => 'تنبيهات النعاس تعمل فقط أثناء رحلة مؤكدة.';

  @override
  String get smsAccepted => 'قبلها نظام الهاتف';

  @override
  String get smsNeedsUser => 'اضغط إرسال في الرسائل';

  @override
  String get callInitiated => 'بدأ الاتصال (لا يعني الرد)';

  @override
  String get callDialer => 'فُتح الاتصال: اضغط اتصال';

  @override
  String get outcomeAllOk => 'تمت جميع الإجراءات المطلوبة';

  @override
  String get outcomePartial => 'اكتملت بعض الإجراءات فقط';

  @override
  String get outcomeFailed => 'فشلت إجراءات الطوارئ';

  @override
  String get outcomeNoContacts => 'لم يُرسل شيء: لا توجد جهات اتصال طوارئ';

  @override
  String get outcomeAwaitingUser => 'بانتظار إجراء منك لإكمال الإرسال';

  @override
  String get statusPartial => 'جزئي';

  @override
  String get sosCallNote => 'بدء الاتصال لا يعني أن أحداً أجاب.';

  @override
  String get smsFallbackOpened =>
      'تعذّر الإرسال التلقائي. فُتح تطبيق الرسائل والرسالة جاهزة: اضغط إرسال.';

  @override
  String get smsNotAllowed =>
      'رسائل الطوارئ التلقائية غير مسموحة. اضغط للسماح بإرسال الرسائل.';

  @override
  String get tileSosNoSms => 'الرسائل غير مسموحة';

  @override
  String get drivePromptTitle => 'يبدو أنك تقود الآن';

  @override
  String get drivePromptText => 'هل تريد تفعيل تتبع الانتباه؟';

  @override
  String get drivePromptYes => 'نعم، فعّل التتبع';

  @override
  String get drivePromptNo => 'ليس الآن';

  @override
  String get askOnDrivingTitle => 'اسألني عند اكتشاف القيادة';

  @override
  String get askOnDrivingHint =>
      'رسالة على الشاشة تسأل هل تريد تفعيل تتبع الانتباه';

  @override
  String get permIntroTitle => 'الأذونات';

  @override
  String get permIntroText =>
      'يحتاج SafeDrive هذه الأذونات ليعمل كاملًا. فعّل ما تريد الآن، ويمكنك تغييرها لاحقًا من الإعدادات > الخصوصية.';

  @override
  String get permWhyCamera =>
      'لمراقبة العينين وإنذارك عند النعاس. الصور لا تغادر الهاتف.';

  @override
  String get permWhyLocation =>
      'لاكتشاف القيادة وإرسال موقعك في رسالة الطوارئ.';

  @override
  String get permWhyActivity => 'لمعرفة أنك في سيارة دون تشغيل الكاميرا.';

  @override
  String get permWhyNotifications => 'للإنذارات ولسؤالك عند اكتشاف القيادة.';

  @override
  String get permWhySms => 'لإرسال رسالة الطوارئ تلقائيًا إلى جهات اتصالك.';

  @override
  String get permWhyPhone => 'للاتصال بخدمات الطوارئ عند الحاجة.';

  @override
  String get permEnable => 'تفعيل';

  @override
  String get permContinue => 'متابعة';

  @override
  String get permAllGranted => 'كل الأذونات مفعّلة';

  @override
  String get permOverlay => 'الظهور فوق التطبيقات';

  @override
  String get permWhyOverlay =>
      'ليظهر سؤال «فعّل التتبع؟» كنافذة صغيرة فوق أي تطبيق عند اكتشاف القيادة، حتى والتطبيق مغلق.';

  @override
  String get endSessionTitle => 'إنهاء المراقبة؟';

  @override
  String get endSessionText => 'سيتوقف تتبع الانتباه وتنتهي الرحلة الحالية.';

  @override
  String get endSessionConfirm => 'إنهاء';

  @override
  String get ringTapToStart => 'اضغط للبدء';

  @override
  String get ringTapToEnd => 'اضغط للإنهاء';

  @override
  String get permMissingTitle => 'بعض الأذونات مغلقة';

  @override
  String get permMissingText =>
      'ليعمل SafeDrive AI بالكامل (كشف النعاس في الخلفية، التنبيهات، رسائل الطوارئ)، فعّل الأذونات التالية:';

  @override
  String get permLater => 'لاحقاً';
}
