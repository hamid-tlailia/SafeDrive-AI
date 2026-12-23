import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In ar, this message translates to:
  /// **'SafeDrive AI'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In ar, this message translates to:
  /// **'رفيقك الذكي\nلقيادة آمنة'**
  String get tagline;

  /// No description provided for @navHome.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get navHome;

  /// No description provided for @navTrips.
  ///
  /// In ar, this message translates to:
  /// **'الرحلات'**
  String get navTrips;

  /// No description provided for @navSettings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get navSettings;

  /// No description provided for @dashDrivingNow.
  ///
  /// In ar, this message translates to:
  /// **'أنت تقود الآن'**
  String get dashDrivingNow;

  /// No description provided for @dashSafeDriving.
  ///
  /// In ar, this message translates to:
  /// **'بقيادة آمنة'**
  String get dashSafeDriving;

  /// No description provided for @dashNotDriving.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد رحلة نشطة'**
  String get dashNotDriving;

  /// No description provided for @dashWaitingDrive.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار بدء القيادة'**
  String get dashWaitingDrive;

  /// No description provided for @dashDetecting.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من القيادة…'**
  String get dashDetecting;

  /// No description provided for @dashAttentionLow.
  ///
  /// In ar, this message translates to:
  /// **'انتبه للطريق'**
  String get dashAttentionLow;

  /// No description provided for @dashStopped.
  ///
  /// In ar, this message translates to:
  /// **'متوقف مؤقتاً'**
  String get dashStopped;

  /// No description provided for @tileSos.
  ///
  /// In ar, this message translates to:
  /// **'SOS'**
  String get tileSos;

  /// No description provided for @tileSosReady.
  ///
  /// In ar, this message translates to:
  /// **'جاهز'**
  String get tileSosReady;

  /// No description provided for @tileSosNoContacts.
  ///
  /// In ar, this message translates to:
  /// **'أضف جهة'**
  String get tileSosNoContacts;

  /// No description provided for @tileLocation.
  ///
  /// In ar, this message translates to:
  /// **'الموقع'**
  String get tileLocation;

  /// No description provided for @tileLocationFixed.
  ///
  /// In ar, this message translates to:
  /// **'محدد'**
  String get tileLocationFixed;

  /// No description provided for @tileLocationUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح'**
  String get tileLocationUnavailable;

  /// No description provided for @tileMonitoring.
  ///
  /// In ar, this message translates to:
  /// **'مراقبة السائق'**
  String get tileMonitoring;

  /// No description provided for @tileMonitoringActive.
  ///
  /// In ar, this message translates to:
  /// **'نشطة'**
  String get tileMonitoringActive;

  /// No description provided for @tileMonitoringOff.
  ///
  /// In ar, this message translates to:
  /// **'متوقفة'**
  String get tileMonitoringOff;

  /// No description provided for @tileMonitoringNoFace.
  ///
  /// In ar, this message translates to:
  /// **'لا وجه'**
  String get tileMonitoringNoFace;

  /// No description provided for @startMonitoring.
  ///
  /// In ar, this message translates to:
  /// **'بدء المراقبة'**
  String get startMonitoring;

  /// No description provided for @stopMonitoring.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف المراقبة'**
  String get stopMonitoring;

  /// No description provided for @autoDetectOn.
  ///
  /// In ar, this message translates to:
  /// **'الاكتشاف التلقائي للقيادة مفعّل'**
  String get autoDetectOn;

  /// No description provided for @autoDetectOff.
  ///
  /// In ar, this message translates to:
  /// **'الاكتشاف التلقائي متوقف — ابدأ يدوياً'**
  String get autoDetectOff;

  /// No description provided for @monTitle.
  ///
  /// In ar, this message translates to:
  /// **'مراقبة السائق'**
  String get monTitle;

  /// No description provided for @monAttentionGood.
  ///
  /// In ar, this message translates to:
  /// **'الانتباه جيد'**
  String get monAttentionGood;

  /// No description provided for @monAttentionModerate.
  ///
  /// In ar, this message translates to:
  /// **'الانتباه متوسط'**
  String get monAttentionModerate;

  /// No description provided for @monAttentionLow.
  ///
  /// In ar, this message translates to:
  /// **'الانتباه منخفض'**
  String get monAttentionLow;

  /// No description provided for @monCalibrating.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ المعايرة…'**
  String get monCalibrating;

  /// No description provided for @monTrackingUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'التتبع غير متاح'**
  String get monTrackingUnavailable;

  /// No description provided for @monNoFace.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم اكتشاف الوجه'**
  String get monNoFace;

  /// No description provided for @monNoFaceHint.
  ///
  /// In ar, this message translates to:
  /// **'ضع الهاتف أمامك بحيث يظهر وجهك كاملاً'**
  String get monNoFaceHint;

  /// No description provided for @monLowQuality.
  ///
  /// In ar, this message translates to:
  /// **'جودة التتبع منخفضة'**
  String get monLowQuality;

  /// No description provided for @monLowQualityHint.
  ///
  /// In ar, this message translates to:
  /// **'الإضاءة ضعيفة أو الوجه بعيد/مائل'**
  String get monLowQualityHint;

  /// No description provided for @monCameraOff.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا غير مفعّلة'**
  String get monCameraOff;

  /// No description provided for @monCameraOffHint.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ المراقبة لتشغيل الكاميرا الأمامية'**
  String get monCameraOffHint;

  /// No description provided for @monCameraError.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تشغيل الكاميرا'**
  String get monCameraError;

  /// No description provided for @monCameraPermission.
  ///
  /// In ar, this message translates to:
  /// **'يلزم إذن الكاميرا لمراقبة الانتباه'**
  String get monCameraPermission;

  /// No description provided for @monGrantPermission.
  ///
  /// In ar, this message translates to:
  /// **'منح الإذن'**
  String get monGrantPermission;

  /// No description provided for @monHeadPosition.
  ///
  /// In ar, this message translates to:
  /// **'وضع الرأس'**
  String get monHeadPosition;

  /// No description provided for @monHeadStable.
  ///
  /// In ar, this message translates to:
  /// **'مستقر'**
  String get monHeadStable;

  /// No description provided for @monHeadDown.
  ///
  /// In ar, this message translates to:
  /// **'منخفض'**
  String get monHeadDown;

  /// No description provided for @monHeadAway.
  ///
  /// In ar, this message translates to:
  /// **'ملتفت'**
  String get monHeadAway;

  /// No description provided for @monBlinkRate.
  ///
  /// In ar, this message translates to:
  /// **'معدل الرمش'**
  String get monBlinkRate;

  /// No description provided for @monPerMinute.
  ///
  /// In ar, this message translates to:
  /// **'{n}/دقيقة'**
  String monPerMinute(String n);

  /// No description provided for @monEyeOpen.
  ///
  /// In ar, this message translates to:
  /// **'فتح العين'**
  String get monEyeOpen;

  /// No description provided for @monContinuous.
  ///
  /// In ar, this message translates to:
  /// **'يتم تحليل علامات النعاس\nبشكل مستمر'**
  String get monContinuous;

  /// No description provided for @monLocalOnly.
  ///
  /// In ar, this message translates to:
  /// **'المعالجة على جهازك فقط — لا يتم حفظ أي صور'**
  String get monLocalOnly;

  /// No description provided for @monPerclos.
  ///
  /// In ar, this message translates to:
  /// **'PERCLOS'**
  String get monPerclos;

  /// No description provided for @monYawns.
  ///
  /// In ar, this message translates to:
  /// **'التثاؤب'**
  String get monYawns;

  /// No description provided for @monNods.
  ///
  /// In ar, this message translates to:
  /// **'إيماءات الرأس'**
  String get monNods;

  /// No description provided for @earlyTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه النعاس المبكر'**
  String get earlyTitle;

  /// No description provided for @earlySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'قد تظهر عليك علامات النعاس'**
  String get earlySubtitle;

  /// No description provided for @earlyAdvice.
  ///
  /// In ar, this message translates to:
  /// **'خذ استراحة قصيرة\nفي مكان آمن'**
  String get earlyAdvice;

  /// No description provided for @earlyOk.
  ///
  /// In ar, this message translates to:
  /// **'حسناً'**
  String get earlyOk;

  /// No description provided for @earlyIgnore.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل'**
  String get earlyIgnore;

  /// No description provided for @earlyIgnoreIn.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل ({n} ثوانٍ)'**
  String earlyIgnoreIn(int n);

  /// No description provided for @criticalTitle.
  ///
  /// In ar, this message translates to:
  /// **'خطر مرتفع!'**
  String get criticalTitle;

  /// No description provided for @criticalStopNow.
  ///
  /// In ar, this message translates to:
  /// **'يرجى التوقف فوراً'**
  String get criticalStopNow;

  /// No description provided for @criticalStopButton.
  ///
  /// In ar, this message translates to:
  /// **'توقف الآن'**
  String get criticalStopButton;

  /// No description provided for @criticalWillCall.
  ///
  /// In ar, this message translates to:
  /// **'سيتم الاتصال بالطوارئ\nإذا لم تستجب خلال {n} ثانية'**
  String criticalWillCall(int n);

  /// No description provided for @reasonProlongedClosure.
  ///
  /// In ar, this message translates to:
  /// **'تم اكتشاف إغلاق مطوّل للعين'**
  String get reasonProlongedClosure;

  /// No description provided for @reasonPerclos.
  ///
  /// In ar, this message translates to:
  /// **'تم اكتشاف إغلاق متكرر للعين'**
  String get reasonPerclos;

  /// No description provided for @reasonYawning.
  ///
  /// In ar, this message translates to:
  /// **'تثاؤب متكرر'**
  String get reasonYawning;

  /// No description provided for @reasonNodding.
  ///
  /// In ar, this message translates to:
  /// **'إيماءات متكررة للرأس'**
  String get reasonNodding;

  /// No description provided for @reasonHeadDown.
  ///
  /// In ar, this message translates to:
  /// **'الرأس منخفض لفترة طويلة'**
  String get reasonHeadDown;

  /// No description provided for @reasonDistraction.
  ///
  /// In ar, this message translates to:
  /// **'النظر بعيداً عن الطريق'**
  String get reasonDistraction;

  /// No description provided for @reasonCombined.
  ///
  /// In ar, this message translates to:
  /// **'عدة علامات نعاس في الوقت نفسه'**
  String get reasonCombined;

  /// No description provided for @crashTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم اكتشاف حادث محتمل!'**
  String get crashTitle;

  /// No description provided for @crashAreYouOk.
  ///
  /// In ar, this message translates to:
  /// **'هل أنت بخير؟'**
  String get crashAreYouOk;

  /// No description provided for @crashImOk.
  ///
  /// In ar, this message translates to:
  /// **'أنا بخير'**
  String get crashImOk;

  /// No description provided for @crashHelp.
  ///
  /// In ar, this message translates to:
  /// **'طلب المساعدة'**
  String get crashHelp;

  /// No description provided for @crashWillCall.
  ///
  /// In ar, this message translates to:
  /// **'سيتم الاتصال بالطوارئ\nإذا لم تستجب خلال {n} ثانية'**
  String crashWillCall(int n);

  /// No description provided for @sosTitle.
  ///
  /// In ar, this message translates to:
  /// **'الاتصال بالطوارئ'**
  String get sosTitle;

  /// No description provided for @sosCountdown.
  ///
  /// In ar, this message translates to:
  /// **'سيبدأ الإرسال خلال {n} ثوانٍ'**
  String sosCountdown(int n);

  /// No description provided for @sosLocating.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحديد موقعك…'**
  String get sosLocating;

  /// No description provided for @sosSending.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ إرسال موقعك\nوالاتصال بجهات الطوارئ…'**
  String get sosSending;

  /// No description provided for @sosCalling.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ الاتصال بجهة الطوارئ الرئيسية…'**
  String get sosCalling;

  /// No description provided for @sosCompleted.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت عملية الطوارئ'**
  String get sosCompleted;

  /// No description provided for @sosCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء العملية'**
  String get sosCancelled;

  /// No description provided for @sosNoContacts.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد جهات اتصال للطوارئ. أضف جهة من الإعدادات.'**
  String get sosNoContacts;

  /// No description provided for @sosStepLocation.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الموقع الجغرافي'**
  String get sosStepLocation;

  /// No description provided for @sosStepCall.
  ///
  /// In ar, this message translates to:
  /// **'الاتصال بجهة الطوارئ'**
  String get sosStepCall;

  /// No description provided for @sosStepNotify.
  ///
  /// In ar, this message translates to:
  /// **'إشعار جهات الاتصال'**
  String get sosStepNotify;

  /// No description provided for @sosCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء العملية'**
  String get sosCancel;

  /// No description provided for @sosClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get sosClose;

  /// No description provided for @sosCallNumber.
  ///
  /// In ar, this message translates to:
  /// **'اتصل بـ {n}'**
  String sosCallNumber(String n);

  /// No description provided for @sosStart.
  ///
  /// In ar, this message translates to:
  /// **'طلب المساعدة (SOS)'**
  String get sosStart;

  /// No description provided for @sosLocationUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'الموقع غير متاح'**
  String get sosLocationUnavailable;

  /// No description provided for @sosAccuracy.
  ///
  /// In ar, this message translates to:
  /// **'الدقة ±{m} م'**
  String sosAccuracy(int m);

  /// No description provided for @sosLastKnown.
  ///
  /// In ar, this message translates to:
  /// **'آخر موقع معروف'**
  String get sosLastKnown;

  /// No description provided for @statusPending.
  ///
  /// In ar, this message translates to:
  /// **'قيد الانتظار'**
  String get statusPending;

  /// No description provided for @statusInProgress.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التنفيذ'**
  String get statusInProgress;

  /// No description provided for @statusSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get statusSuccess;

  /// No description provided for @statusFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل'**
  String get statusFailed;

  /// No description provided for @statusUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح'**
  String get statusUnavailable;

  /// No description provided for @statusNeedsUser.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار تأكيدك'**
  String get statusNeedsUser;

  /// No description provided for @statusSkipped.
  ///
  /// In ar, this message translates to:
  /// **'تم التخطي'**
  String get statusSkipped;

  /// No description provided for @sosSmsTo.
  ///
  /// In ar, this message translates to:
  /// **'رسالة إلى {name}'**
  String sosSmsTo(String name);

  /// No description provided for @sosCallTo.
  ///
  /// In ar, this message translates to:
  /// **'مكالمة إلى {name}'**
  String sosCallTo(String name);

  /// No description provided for @sosSentNote.
  ///
  /// In ar, this message translates to:
  /// **'الرسائل المُرسلة لا يمكن استرجاعها بعد الإلغاء.'**
  String get sosSentNote;

  /// No description provided for @tripTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الرحلة'**
  String get tripTitle;

  /// No description provided for @tripsTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل الرحلات'**
  String get tripsTitle;

  /// No description provided for @tripsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد رحلات مسجلة بعد'**
  String get tripsEmpty;

  /// No description provided for @tripDistance.
  ///
  /// In ar, this message translates to:
  /// **'المسافة'**
  String get tripDistance;

  /// No description provided for @tripDuration.
  ///
  /// In ar, this message translates to:
  /// **'المدة'**
  String get tripDuration;

  /// No description provided for @tripKm.
  ///
  /// In ar, this message translates to:
  /// **'{v} كم'**
  String tripKm(String v);

  /// No description provided for @tripHoursMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{h} ساعة {m} دقيقة'**
  String tripHoursMinutes(int h, int m);

  /// No description provided for @tripMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{m} دقيقة'**
  String tripMinutes(int m);

  /// No description provided for @tripAttention.
  ///
  /// In ar, this message translates to:
  /// **'مستوى الانتباه'**
  String get tripAttention;

  /// No description provided for @tripExcellent.
  ///
  /// In ar, this message translates to:
  /// **'ممتاز'**
  String get tripExcellent;

  /// No description provided for @tripGood.
  ///
  /// In ar, this message translates to:
  /// **'جيد'**
  String get tripGood;

  /// No description provided for @tripFair.
  ///
  /// In ar, this message translates to:
  /// **'مقبول'**
  String get tripFair;

  /// No description provided for @tripPoor.
  ///
  /// In ar, this message translates to:
  /// **'ضعيف'**
  String get tripPoor;

  /// No description provided for @tripNoData.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بيانات'**
  String get tripNoData;

  /// No description provided for @tripDrowsinessIndex.
  ///
  /// In ar, this message translates to:
  /// **'مؤشر النعاس خلال الرحلة'**
  String get tripDrowsinessIndex;

  /// No description provided for @legendNormal.
  ///
  /// In ar, this message translates to:
  /// **'طبيعي'**
  String get legendNormal;

  /// No description provided for @legendWarning.
  ///
  /// In ar, this message translates to:
  /// **'تحذير'**
  String get legendWarning;

  /// No description provided for @legendDanger.
  ///
  /// In ar, this message translates to:
  /// **'خطر'**
  String get legendDanger;

  /// No description provided for @tripAvgSpeed.
  ///
  /// In ar, this message translates to:
  /// **'متوسط السرعة'**
  String get tripAvgSpeed;

  /// No description provided for @tripMaxSpeed.
  ///
  /// In ar, this message translates to:
  /// **'أقصى سرعة'**
  String get tripMaxSpeed;

  /// No description provided for @tripKmh.
  ///
  /// In ar, this message translates to:
  /// **'{v} كم/س'**
  String tripKmh(String v);

  /// No description provided for @tripSafetySummary.
  ///
  /// In ar, this message translates to:
  /// **'ملخص السلامة'**
  String get tripSafetySummary;

  /// No description provided for @tripEarlyWarnings.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات مبكرة'**
  String get tripEarlyWarnings;

  /// No description provided for @tripCriticalWarnings.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات خطر'**
  String get tripCriticalWarnings;

  /// No description provided for @tripCrashCandidates.
  ///
  /// In ar, this message translates to:
  /// **'حوادث محتملة'**
  String get tripCrashCandidates;

  /// No description provided for @tripEmergencies.
  ///
  /// In ar, this message translates to:
  /// **'حالات طوارئ'**
  String get tripEmergencies;

  /// No description provided for @tripRoute.
  ///
  /// In ar, this message translates to:
  /// **'مسار الرحلة'**
  String get tripRoute;

  /// No description provided for @tripNoRoute.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم حفظ المسار (معطّل في الخصوصية أو لا توجد إشارة GPS)'**
  String get tripNoRoute;

  /// No description provided for @tripDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف الرحلة'**
  String get tripDelete;

  /// No description provided for @tripDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد حذف هذه الرحلة نهائياً؟'**
  String get tripDeleteConfirm;

  /// No description provided for @tripFilterDate.
  ///
  /// In ar, this message translates to:
  /// **'تصفية حسب التاريخ'**
  String get tripFilterDate;

  /// No description provided for @tripFilterClear.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التصفية'**
  String get tripFilterClear;

  /// No description provided for @tripInProgress.
  ///
  /// In ar, this message translates to:
  /// **'جارية'**
  String get tripInProgress;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get delete;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @edit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get edit;

  /// No description provided for @add.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get add;

  /// No description provided for @close.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get close;

  /// No description provided for @notAvailable.
  ///
  /// In ar, this message translates to:
  /// **'غير متاح'**
  String get notAvailable;

  /// No description provided for @settingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settingsTitle;

  /// No description provided for @settingsVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {v}'**
  String settingsVersion(String v);

  /// No description provided for @setContacts.
  ///
  /// In ar, this message translates to:
  /// **'جهات الاتصال للطوارئ'**
  String get setContacts;

  /// No description provided for @setContactsCount.
  ///
  /// In ar, this message translates to:
  /// **'({n} جهات)'**
  String setContactsCount(int n);

  /// No description provided for @setEmergency.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الطوارئ'**
  String get setEmergency;

  /// No description provided for @setAlerts.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات التنبيهات'**
  String get setAlerts;

  /// No description provided for @setCamera.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا والرؤية'**
  String get setCamera;

  /// No description provided for @setPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'الخصوصية والأمان'**
  String get setPrivacy;

  /// No description provided for @setTrips.
  ///
  /// In ar, this message translates to:
  /// **'سجل الرحلات'**
  String get setTrips;

  /// No description provided for @setGeneral.
  ///
  /// In ar, this message translates to:
  /// **'عام'**
  String get setGeneral;

  /// No description provided for @setAbout.
  ///
  /// In ar, this message translates to:
  /// **'حول التطبيق'**
  String get setAbout;

  /// No description provided for @setShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة التطبيق'**
  String get setShare;

  /// No description provided for @shareText.
  ///
  /// In ar, this message translates to:
  /// **'SafeDrive AI — مساعد سلامة القيادة على جهازك.'**
  String get shareText;

  /// No description provided for @contactsTitle.
  ///
  /// In ar, this message translates to:
  /// **'جهات الاتصال للطوارئ'**
  String get contactsTitle;

  /// No description provided for @contactsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لم تتم إضافة أي جهة اتصال بعد'**
  String get contactsEmpty;

  /// No description provided for @contactAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة جهة اتصال'**
  String get contactAdd;

  /// No description provided for @contactEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل جهة الاتصال'**
  String get contactEdit;

  /// No description provided for @contactName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get contactName;

  /// No description provided for @contactPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف (مع رمز الدولة مثل ‎+974)'**
  String get contactPhone;

  /// No description provided for @contactRelation.
  ///
  /// In ar, this message translates to:
  /// **'صلة القرابة (اختياري)'**
  String get contactRelation;

  /// No description provided for @contactPriority.
  ///
  /// In ar, this message translates to:
  /// **'الأولوية {n}'**
  String contactPriority(int n);

  /// No description provided for @contactPrimary.
  ///
  /// In ar, this message translates to:
  /// **'الجهة الرئيسية — يتم الاتصال بها أولاً'**
  String get contactPrimary;

  /// No description provided for @contactInvalidName.
  ///
  /// In ar, this message translates to:
  /// **'أدخل اسماً صحيحاً (حتى 60 حرفاً)'**
  String get contactInvalidName;

  /// No description provided for @contactInvalidPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم غير صالح'**
  String get contactInvalidPhone;

  /// No description provided for @contactMax.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأقصى 5 جهات'**
  String get contactMax;

  /// No description provided for @contactDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حذف {name}؟'**
  String contactDeleteConfirm(String name);

  /// No description provided for @contactMoveUp.
  ///
  /// In ar, this message translates to:
  /// **'رفع الأولوية'**
  String get contactMoveUp;

  /// No description provided for @emgMessage.
  ///
  /// In ar, this message translates to:
  /// **'نص رسالة الطوارئ'**
  String get emgMessage;

  /// No description provided for @emgMessageHint.
  ///
  /// In ar, this message translates to:
  /// **'يُضاف الموقع والوقت تلقائياً'**
  String get emgMessageHint;

  /// No description provided for @emgCrashCountdown.
  ///
  /// In ar, this message translates to:
  /// **'مهلة تأكيد الحادث'**
  String get emgCrashCountdown;

  /// No description provided for @emgSosCountdown.
  ///
  /// In ar, this message translates to:
  /// **'مهلة إلغاء SOS اليدوي'**
  String get emgSosCountdown;

  /// No description provided for @emgSeconds.
  ///
  /// In ar, this message translates to:
  /// **'{n} ثانية'**
  String emgSeconds(int n);

  /// No description provided for @emgCallPrimary.
  ///
  /// In ar, this message translates to:
  /// **'الاتصال تلقائياً بالجهة الرئيسية'**
  String get emgCallPrimary;

  /// No description provided for @emgCriticalToSos.
  ///
  /// In ar, this message translates to:
  /// **'بدء الطوارئ عند عدم الاستجابة لتنبيه الخطر'**
  String get emgCriticalToSos;

  /// No description provided for @emgNumber.
  ///
  /// In ar, this message translates to:
  /// **'رقم الطوارئ المحلي'**
  String get emgNumber;

  /// No description provided for @emgNumberHint.
  ///
  /// In ar, this message translates to:
  /// **'قطر: 999. يتطلب الاتصال به تأكيدك دائماً.'**
  String get emgNumberHint;

  /// No description provided for @emgCrashDetection.
  ///
  /// In ar, this message translates to:
  /// **'كشف الحوادث'**
  String get emgCrashDetection;

  /// No description provided for @emgSmsPermission.
  ///
  /// In ar, this message translates to:
  /// **'إذن إرسال الرسائل'**
  String get emgSmsPermission;

  /// No description provided for @emgCallPermission.
  ///
  /// In ar, this message translates to:
  /// **'إذن إجراء المكالمات'**
  String get emgCallPermission;

  /// No description provided for @emgHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل عمليات الطوارئ'**
  String get emgHistory;

  /// No description provided for @emgHistoryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عمليات طوارئ مسجلة'**
  String get emgHistoryEmpty;

  /// No description provided for @emgTest.
  ///
  /// In ar, this message translates to:
  /// **'اختبار آمن (بدون إرسال)'**
  String get emgTest;

  /// No description provided for @emgTestResult.
  ///
  /// In ar, this message translates to:
  /// **'الرسالة التي سيتم إرسالها:'**
  String get emgTestResult;

  /// No description provided for @triggerManual.
  ///
  /// In ar, this message translates to:
  /// **'يدوي'**
  String get triggerManual;

  /// No description provided for @triggerCrash.
  ///
  /// In ar, this message translates to:
  /// **'حادث محتمل'**
  String get triggerCrash;

  /// No description provided for @triggerCritical.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه خطر'**
  String get triggerCritical;

  /// No description provided for @outcomeCancelled.
  ///
  /// In ar, this message translates to:
  /// **'أُلغيت'**
  String get outcomeCancelled;

  /// No description provided for @outcomeCompleted.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت'**
  String get outcomeCompleted;

  /// No description provided for @alSound.
  ///
  /// In ar, this message translates to:
  /// **'أصوات التنبيه'**
  String get alSound;

  /// No description provided for @alVolume.
  ///
  /// In ar, this message translates to:
  /// **'مستوى الصوت'**
  String get alVolume;

  /// No description provided for @alVibration.
  ///
  /// In ar, this message translates to:
  /// **'الاهتزاز'**
  String get alVibration;

  /// No description provided for @alSensitivity.
  ///
  /// In ar, this message translates to:
  /// **'حساسية كشف النعاس'**
  String get alSensitivity;

  /// No description provided for @sensLow.
  ///
  /// In ar, this message translates to:
  /// **'منخفضة'**
  String get sensLow;

  /// No description provided for @sensNormal.
  ///
  /// In ar, this message translates to:
  /// **'عادية'**
  String get sensNormal;

  /// No description provided for @sensHigh.
  ///
  /// In ar, this message translates to:
  /// **'عالية'**
  String get sensHigh;

  /// No description provided for @alSensitivityHint.
  ///
  /// In ar, this message translates to:
  /// **'الحساسية العالية تنبّه أبكر لكنها قد تزيد التنبيهات الخاطئة'**
  String get alSensitivityHint;

  /// No description provided for @alTest.
  ///
  /// In ar, this message translates to:
  /// **'تجربة صوت التنبيه'**
  String get alTest;

  /// No description provided for @alThresholds.
  ///
  /// In ar, this message translates to:
  /// **'العتبات الحالية'**
  String get alThresholds;

  /// No description provided for @alClosureEarly.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق العين (تحذير)'**
  String get alClosureEarly;

  /// No description provided for @alClosureCritical.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق العين (خطر)'**
  String get alClosureCritical;

  /// No description provided for @alMs.
  ///
  /// In ar, this message translates to:
  /// **'{n} مللي ثانية'**
  String alMs(int n);

  /// No description provided for @camPermission.
  ///
  /// In ar, this message translates to:
  /// **'إذن الكاميرا'**
  String get camPermission;

  /// No description provided for @camLens.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا المستخدمة'**
  String get camLens;

  /// No description provided for @camFront.
  ///
  /// In ar, this message translates to:
  /// **'الأمامية'**
  String get camFront;

  /// No description provided for @camBack.
  ///
  /// In ar, this message translates to:
  /// **'الخلفية'**
  String get camBack;

  /// No description provided for @camExternal.
  ///
  /// In ar, this message translates to:
  /// **'كاميرا خارجية'**
  String get camExternal;

  /// No description provided for @camExternalInfo.
  ///
  /// In ar, this message translates to:
  /// **'دعم الكاميرات الخارجية (USB UVC / Wi-Fi) غير متاح بعد. البنية جاهزة لإضافته لاحقاً، والكاميرا الأمامية هي الحل الأساسي.'**
  String get camExternalInfo;

  /// No description provided for @camAutoStart.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل المراقبة تلقائياً عند اكتشاف القيادة'**
  String get camAutoStart;

  /// No description provided for @camKeepScreen.
  ///
  /// In ar, this message translates to:
  /// **'إبقاء الشاشة مضاءة أثناء المراقبة'**
  String get camKeepScreen;

  /// No description provided for @camDetectedCameras.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرات المتاحة: {n}'**
  String camDetectedCameras(int n);

  /// No description provided for @prLocal.
  ///
  /// In ar, this message translates to:
  /// **'المعالجة المحلية'**
  String get prLocal;

  /// No description provided for @prLocalInfo.
  ///
  /// In ar, this message translates to:
  /// **'يتم تحليل الوجه والعينين على جهازك فقط. لا يتم حفظ أو رفع أي صورة أو فيديو.'**
  String get prLocalInfo;

  /// No description provided for @prStoreRoute.
  ///
  /// In ar, this message translates to:
  /// **'حفظ مسار الرحلات'**
  String get prStoreRoute;

  /// No description provided for @prStoreRouteHint.
  ///
  /// In ar, this message translates to:
  /// **'يُخزَّن محلياً فقط لعرض الخريطة'**
  String get prStoreRouteHint;

  /// No description provided for @prMapTiles.
  ///
  /// In ar, this message translates to:
  /// **'تحميل الخرائط من الإنترنت'**
  String get prMapTiles;

  /// No description provided for @prMapTilesHint.
  ///
  /// In ar, this message translates to:
  /// **'تحميل صور الخريطة يكشف المنطقة التقريبية لخادم الخرائط (OpenStreetMap)'**
  String get prMapTilesHint;

  /// No description provided for @prRetention.
  ///
  /// In ar, this message translates to:
  /// **'الاحتفاظ بالرحلات'**
  String get prRetention;

  /// No description provided for @prDays.
  ///
  /// In ar, this message translates to:
  /// **'{n} يوماً'**
  String prDays(int n);

  /// No description provided for @prDeleteTrips.
  ///
  /// In ar, this message translates to:
  /// **'حذف كل الرحلات'**
  String get prDeleteTrips;

  /// No description provided for @prDeleteTripsConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيتم حذف كل الرحلات والأحداث نهائياً. متابعة؟'**
  String get prDeleteTripsConfirm;

  /// No description provided for @prDeleteEmergency.
  ///
  /// In ar, this message translates to:
  /// **'حذف سجل الطوارئ'**
  String get prDeleteEmergency;

  /// No description provided for @prPermissions.
  ///
  /// In ar, this message translates to:
  /// **'إدارة الأذونات'**
  String get prPermissions;

  /// No description provided for @prOpenSystemSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح إعدادات النظام'**
  String get prOpenSystemSettings;

  /// No description provided for @prDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم الحذف'**
  String get prDeleted;

  /// No description provided for @permCamera.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا'**
  String get permCamera;

  /// No description provided for @permLocation.
  ///
  /// In ar, this message translates to:
  /// **'الموقع'**
  String get permLocation;

  /// No description provided for @permActivity.
  ///
  /// In ar, this message translates to:
  /// **'النشاط البدني'**
  String get permActivity;

  /// No description provided for @permSms.
  ///
  /// In ar, this message translates to:
  /// **'الرسائل'**
  String get permSms;

  /// No description provided for @permPhone.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف'**
  String get permPhone;

  /// No description provided for @permNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get permNotifications;

  /// No description provided for @permGranted.
  ///
  /// In ar, this message translates to:
  /// **'ممنوح'**
  String get permGranted;

  /// No description provided for @permDenied.
  ///
  /// In ar, this message translates to:
  /// **'مرفوض'**
  String get permDenied;

  /// No description provided for @permPermanentlyDenied.
  ///
  /// In ar, this message translates to:
  /// **'مرفوض نهائياً'**
  String get permPermanentlyDenied;

  /// No description provided for @genLanguage.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get genLanguage;

  /// No description provided for @genArabic.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get genArabic;

  /// No description provided for @genEnglish.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get genEnglish;

  /// No description provided for @genTheme.
  ///
  /// In ar, this message translates to:
  /// **'المظهر'**
  String get genTheme;

  /// No description provided for @genThemeNavy.
  ///
  /// In ar, this message translates to:
  /// **'كحلي داكن'**
  String get genThemeNavy;

  /// No description provided for @genThemeBlack.
  ///
  /// In ar, this message translates to:
  /// **'أسود (AMOLED)'**
  String get genThemeBlack;

  /// No description provided for @genAutoDetect.
  ///
  /// In ar, this message translates to:
  /// **'الاكتشاف التلقائي للقيادة'**
  String get genAutoDetect;

  /// No description provided for @aboutText.
  ///
  /// In ar, this message translates to:
  /// **'SafeDrive AI مساعد لسلامة القيادة يعمل على جهازك. لا يُغني عن الانتباه والقيادة المسؤولة، وليس جهازاً طبياً أو نظاماً معتمداً لكشف الحوادث. لا تقُد وأنت متعب، ولا تستخدم الهاتف باليد أثناء القيادة.'**
  String get aboutText;

  /// No description provided for @aboutLicenses.
  ///
  /// In ar, this message translates to:
  /// **'التراخيص'**
  String get aboutLicenses;

  /// No description provided for @notifDrivingTitle.
  ///
  /// In ar, this message translates to:
  /// **'يبدو أنك بدأت القيادة'**
  String get notifDrivingTitle;

  /// No description provided for @notifDrivingBody.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لبدء مراقبة الانتباه'**
  String get notifDrivingBody;

  /// No description provided for @errGeneric.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ غير متوقع'**
  String get errGeneric;

  /// No description provided for @thermalWarning.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف ساخن — قد تتوقف الكاميرا. أبعده عن أشعة الشمس.'**
  String get thermalWarning;

  /// No description provided for @batteryLow.
  ///
  /// In ar, this message translates to:
  /// **'البطارية منخفضة — صِل الشاحن'**
  String get batteryLow;

  /// No description provided for @gpsUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'إشارة GPS غير متاحة'**
  String get gpsUnavailable;

  /// No description provided for @sensorsUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'حساسات الحركة غير متاحة'**
  String get sensorsUnavailable;

  /// No description provided for @reasonRepeatedClosures.
  ///
  /// In ar, this message translates to:
  /// **'إغماض متكرر للعين خلال الدقائق الأخيرة'**
  String get reasonRepeatedClosures;

  /// No description provided for @monStationaryPaused.
  ///
  /// In ar, this message translates to:
  /// **'السيارة متوقفة: تنبيه إغماض العين الفوري متوقف مؤقتاً، وتُسجَّل علامات التعب'**
  String get monStationaryPaused;

  /// No description provided for @contactPickFromPhone.
  ///
  /// In ar, this message translates to:
  /// **'اختيار من جهات الاتصال'**
  String get contactPickFromPhone;

  /// No description provided for @contactPickNone.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم اختيار جهة اتصال'**
  String get contactPickNone;

  /// No description provided for @navProfile.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي'**
  String get navProfile;

  /// No description provided for @profileTitle.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي'**
  String get profileTitle;

  /// No description provided for @onbWelcome.
  ///
  /// In ar, this message translates to:
  /// **'مرحباً بك في SafeDrive AI'**
  String get onbWelcome;

  /// No description provided for @onbSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل معلوماتك الأساسية. تُحفظ مشفّرة على جهازك فقط، ويمكنك تعديلها لاحقاً.'**
  String get onbSubtitle;

  /// No description provided for @onbStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ'**
  String get onbStart;

  /// No description provided for @profName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الكامل'**
  String get profName;

  /// No description provided for @profBirthYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة الميلاد (اختياري)'**
  String get profBirthYear;

  /// No description provided for @profBloodType.
  ///
  /// In ar, this message translates to:
  /// **'فصيلة الدم (اختياري)'**
  String get profBloodType;

  /// No description provided for @profVehicle.
  ///
  /// In ar, this message translates to:
  /// **'السيارة أو رقم اللوحة (اختياري)'**
  String get profVehicle;

  /// No description provided for @profNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات طبية للطوارئ (اختياري)'**
  String get profNotes;

  /// No description provided for @profShareInSos.
  ///
  /// In ar, this message translates to:
  /// **'إرفاق هذه المعلومات برسائل الطوارئ'**
  String get profShareInSos;

  /// No description provided for @profShareInSosHint.
  ///
  /// In ar, this message translates to:
  /// **'تُرسل فقط إلى جهات اتصال الطوارئ عند طلب المساعدة'**
  String get profShareInSosHint;

  /// No description provided for @profEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المعلومات'**
  String get profEdit;

  /// No description provided for @profDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف الملف الشخصي'**
  String get profDelete;

  /// No description provided for @profDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيتم حذف معلوماتك الشخصية من هذا الجهاز.'**
  String get profDeleteConfirm;

  /// No description provided for @profInvalidYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة غير صالحة'**
  String get profInvalidYear;

  /// No description provided for @profInvalidText.
  ///
  /// In ar, this message translates to:
  /// **'نص غير صالح أو طويل جداً'**
  String get profInvalidText;

  /// No description provided for @profNotSet.
  ///
  /// In ar, this message translates to:
  /// **'غير محدد'**
  String get profNotSet;

  /// No description provided for @profAge.
  ///
  /// In ar, this message translates to:
  /// **'العمر'**
  String get profAge;

  /// No description provided for @profSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم الحفظ'**
  String get profSaved;

  /// No description provided for @profPrivacyNote.
  ///
  /// In ar, this message translates to:
  /// **'لا تُرسل معلوماتك إلى أي خادم. تبقى على جهازك فقط.'**
  String get profPrivacyNote;

  /// No description provided for @genThemeAuto.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي (حسب الهاتف)'**
  String get genThemeAuto;

  /// No description provided for @genThemeLight.
  ///
  /// In ar, this message translates to:
  /// **'فاتح'**
  String get genThemeLight;

  /// No description provided for @drvIdle.
  ///
  /// In ar, this message translates to:
  /// **'غير نشط'**
  String get drvIdle;

  /// No description provided for @drvVerifying.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من وجود مركبة'**
  String get drvVerifying;

  /// No description provided for @drvConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'تم تأكيد القيادة'**
  String get drvConfirmed;

  /// No description provided for @drvManual.
  ///
  /// In ar, this message translates to:
  /// **'رحلة يدوية'**
  String get drvManual;

  /// No description provided for @drvStopped.
  ///
  /// In ar, this message translates to:
  /// **'توقف مؤقت'**
  String get drvStopped;

  /// No description provided for @drvEnded.
  ///
  /// In ar, this message translates to:
  /// **'انتهت الرحلة'**
  String get drvEnded;

  /// No description provided for @drvProgress.
  ///
  /// In ar, this message translates to:
  /// **'التحقق {p}٪'**
  String drvProgress(Object p);

  /// No description provided for @drvEvidenceLow.
  ///
  /// In ar, this message translates to:
  /// **'الأدلة: ضعيفة'**
  String get drvEvidenceLow;

  /// No description provided for @drvEvidenceMedium.
  ///
  /// In ar, this message translates to:
  /// **'الأدلة: متوسطة'**
  String get drvEvidenceMedium;

  /// No description provided for @drvEvidenceHigh.
  ///
  /// In ar, this message translates to:
  /// **'الأدلة: قوية'**
  String get drvEvidenceHigh;

  /// No description provided for @drvWaitingSpeed.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار سرعة GPS موثوقة'**
  String get drvWaitingSpeed;

  /// No description provided for @drvBlockedFoot.
  ///
  /// In ar, this message translates to:
  /// **'رُصد مشي أو دراجة'**
  String get drvBlockedFoot;

  /// No description provided for @drvSessionContinues.
  ///
  /// In ar, this message translates to:
  /// **'الرحلة مستمرة'**
  String get drvSessionContinues;

  /// No description provided for @monCamStarting.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التشغيل'**
  String get monCamStarting;

  /// No description provided for @monCamActive.
  ///
  /// In ar, this message translates to:
  /// **'الكاميرا تعمل'**
  String get monCamActive;

  /// No description provided for @tileFaceNoTrip.
  ///
  /// In ar, this message translates to:
  /// **'وجه مرصود · بلا رحلة'**
  String get tileFaceNoTrip;

  /// No description provided for @monAlertsNeedTrip.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات النعاس تعمل فقط أثناء رحلة مؤكدة.'**
  String get monAlertsNeedTrip;

  /// No description provided for @smsAccepted.
  ///
  /// In ar, this message translates to:
  /// **'قبلها نظام الهاتف'**
  String get smsAccepted;

  /// No description provided for @smsNeedsUser.
  ///
  /// In ar, this message translates to:
  /// **'اضغط إرسال في الرسائل'**
  String get smsNeedsUser;

  /// No description provided for @callInitiated.
  ///
  /// In ar, this message translates to:
  /// **'بدأ الاتصال (لا يعني الرد)'**
  String get callInitiated;

  /// No description provided for @callDialer.
  ///
  /// In ar, this message translates to:
  /// **'فُتح الاتصال: اضغط اتصال'**
  String get callDialer;

  /// No description provided for @outcomeAllOk.
  ///
  /// In ar, this message translates to:
  /// **'تمت جميع الإجراءات المطلوبة'**
  String get outcomeAllOk;

  /// No description provided for @outcomePartial.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت بعض الإجراءات فقط'**
  String get outcomePartial;

  /// No description provided for @outcomeFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشلت إجراءات الطوارئ'**
  String get outcomeFailed;

  /// No description provided for @outcomeNoContacts.
  ///
  /// In ar, this message translates to:
  /// **'لم يُرسل شيء: لا توجد جهات اتصال طوارئ'**
  String get outcomeNoContacts;

  /// No description provided for @outcomeAwaitingUser.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار إجراء منك لإكمال الإرسال'**
  String get outcomeAwaitingUser;

  /// No description provided for @statusPartial.
  ///
  /// In ar, this message translates to:
  /// **'جزئي'**
  String get statusPartial;

  /// No description provided for @sosCallNote.
  ///
  /// In ar, this message translates to:
  /// **'بدء الاتصال لا يعني أن أحداً أجاب.'**
  String get sosCallNote;

  /// No description provided for @smsFallbackOpened.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الإرسال التلقائي. فُتح تطبيق الرسائل والرسالة جاهزة: اضغط إرسال.'**
  String get smsFallbackOpened;

  /// No description provided for @smsNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'رسائل الطوارئ التلقائية غير مسموحة. اضغط للسماح بإرسال الرسائل.'**
  String get smsNotAllowed;

  /// No description provided for @tileSosNoSms.
  ///
  /// In ar, this message translates to:
  /// **'الرسائل غير مسموحة'**
  String get tileSosNoSms;

  /// No description provided for @drivePromptTitle.
  ///
  /// In ar, this message translates to:
  /// **'يبدو أنك تقود الآن'**
  String get drivePromptTitle;

  /// No description provided for @drivePromptText.
  ///
  /// In ar, this message translates to:
  /// **'هل تريد تفعيل تتبع الانتباه؟'**
  String get drivePromptText;

  /// No description provided for @drivePromptYes.
  ///
  /// In ar, this message translates to:
  /// **'نعم، فعّل التتبع'**
  String get drivePromptYes;

  /// No description provided for @drivePromptNo.
  ///
  /// In ar, this message translates to:
  /// **'ليس الآن'**
  String get drivePromptNo;

  /// No description provided for @askOnDrivingTitle.
  ///
  /// In ar, this message translates to:
  /// **'اسألني عند اكتشاف القيادة'**
  String get askOnDrivingTitle;

  /// No description provided for @askOnDrivingHint.
  ///
  /// In ar, this message translates to:
  /// **'رسالة على الشاشة تسأل هل تريد تفعيل تتبع الانتباه'**
  String get askOnDrivingHint;

  /// No description provided for @permIntroTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأذونات'**
  String get permIntroTitle;

  /// No description provided for @permIntroText.
  ///
  /// In ar, this message translates to:
  /// **'يحتاج SafeDrive هذه الأذونات ليعمل كاملًا. فعّل ما تريد الآن، ويمكنك تغييرها لاحقًا من الإعدادات > الخصوصية.'**
  String get permIntroText;

  /// No description provided for @permWhyCamera.
  ///
  /// In ar, this message translates to:
  /// **'لمراقبة العينين وإنذارك عند النعاس. الصور لا تغادر الهاتف.'**
  String get permWhyCamera;

  /// No description provided for @permWhyLocation.
  ///
  /// In ar, this message translates to:
  /// **'لاكتشاف القيادة وإرسال موقعك في رسالة الطوارئ.'**
  String get permWhyLocation;

  /// No description provided for @permWhyActivity.
  ///
  /// In ar, this message translates to:
  /// **'لمعرفة أنك في سيارة دون تشغيل الكاميرا.'**
  String get permWhyActivity;

  /// No description provided for @permWhyNotifications.
  ///
  /// In ar, this message translates to:
  /// **'للإنذارات ولسؤالك عند اكتشاف القيادة.'**
  String get permWhyNotifications;

  /// No description provided for @permWhySms.
  ///
  /// In ar, this message translates to:
  /// **'لإرسال رسالة الطوارئ تلقائيًا إلى جهات اتصالك.'**
  String get permWhySms;

  /// No description provided for @permWhyPhone.
  ///
  /// In ar, this message translates to:
  /// **'للاتصال بخدمات الطوارئ عند الحاجة.'**
  String get permWhyPhone;

  /// No description provided for @permEnable.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get permEnable;

  /// No description provided for @permContinue.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get permContinue;

  /// No description provided for @permAllGranted.
  ///
  /// In ar, this message translates to:
  /// **'كل الأذونات مفعّلة'**
  String get permAllGranted;

  /// No description provided for @permOverlay.
  ///
  /// In ar, this message translates to:
  /// **'الظهور فوق التطبيقات'**
  String get permOverlay;

  /// No description provided for @permWhyOverlay.
  ///
  /// In ar, this message translates to:
  /// **'ليظهر سؤال «فعّل التتبع؟» كنافذة صغيرة فوق أي تطبيق عند اكتشاف القيادة، حتى والتطبيق مغلق.'**
  String get permWhyOverlay;

  /// No description provided for @endSessionTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء المراقبة؟'**
  String get endSessionTitle;

  /// No description provided for @endSessionText.
  ///
  /// In ar, this message translates to:
  /// **'سيتوقف تتبع الانتباه وتنتهي الرحلة الحالية.'**
  String get endSessionText;

  /// No description provided for @endSessionConfirm.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء'**
  String get endSessionConfirm;

  /// No description provided for @ringTapToStart.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للبدء'**
  String get ringTapToStart;

  /// No description provided for @ringTapToEnd.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للإنهاء'**
  String get ringTapToEnd;

  /// No description provided for @permMissingTitle.
  ///
  /// In ar, this message translates to:
  /// **'بعض الأذونات مغلقة'**
  String get permMissingTitle;

  /// No description provided for @permMissingText.
  ///
  /// In ar, this message translates to:
  /// **'ليعمل SafeDrive AI بالكامل (كشف النعاس في الخلفية، التنبيهات، رسائل الطوارئ)، فعّل الأذونات التالية:'**
  String get permMissingText;

  /// No description provided for @permLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقاً'**
  String get permLater;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
