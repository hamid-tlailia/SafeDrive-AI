import 'package:flutter/foundation.dart';

import '../../features/emergency/data/contacts_repository.dart';
import '../../features/emergency/domain/emergency_models.dart';
import '../../features/emergency/domain/emergency_workflow.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../features/profile/domain/driver_profile.dart';
import '../../features/settings/data/settings_repository.dart';
import '../../features/settings/domain/app_settings.dart';
import 'session_controller.dart';

/// App-wide preferences and emergency contacts.
class AppController extends ChangeNotifier {
  AppController({required this.settingsRepo, required this.contactsRepo, ProfileRepository? profileRepo})
      : profileRepo = profileRepo ?? ProfileRepository();

  final SettingsRepository settingsRepo;
  final ContactsRepository contactsRepo;
  final ProfileRepository profileRepo;

  /// Driver profile; null until entered. [profileLoaded] is false when storage
  /// was not read (tests, read error): onboarding is only shown when the
  /// profile was read and is absent.
  DriverProfile? profile;
  bool profileLoaded = false;
  bool get needsOnboarding => profileLoaded && profile == null;

  /// First launch, after the profile: show the permissions list once.
  /// Like onboarding, only when storage was actually read.
  bool get needsPermissionsIntro => profileLoaded && profile != null && !settings.permissionsIntroSeen;
  SessionController? session;
  EmergencyWorkflow? emergency;

  AppSettings settings = const AppSettings();
  List<EmergencyContact> contacts = const [];

  Future<void> load() async {
    settings = await settingsRepo.load();
    contacts = await contactsRepo.load();
    final (loaded, p) = await profileRepo.load();
    profileLoaded = loaded;
    profile = p;
    _push();
  }

  Future<void> saveProfile(DriverProfile p) async {
    await profileRepo.save(p);
    profile = p;
    profileLoaded = true;
    _push();
    notifyListeners();
  }

  Future<void> deleteProfile() async {
    await profileRepo.delete();
    profile = null;
    _push();
    notifyListeners();
  }

  Future<void> update(AppSettings s) async {
    final autoChanged = s.autoDetectDriving != settings.autoDetectDriving;
    settings = s;
    _push();
    notifyListeners();
    await settingsRepo.save(s);
    if (autoChanged) await session?.enableAutoDetection(s.autoDetectDriving);
  }

  void _push() {
    session?.applySettings(settings);
    emergency?.config = EmergencyConfig(
      crashCountdownSec: settings.crashCountdownSec,
      sosCountdownSec: settings.sosCountdownSec,
      callPrimaryContact: settings.callPrimaryContact,
      locale: settings.locale,
      profileLine: (profile?.shareInSos ?? false) ? profile!.sosLine(arabic: settings.locale == 'ar') : null,
      messageTemplate: settings.emergencyMessage.trim().isNotEmpty
          ? settings.emergencyMessage.trim()
          : (settings.locale == 'ar' ? EmergencyConfig.defaultTemplateAr : EmergencyConfig.defaultTemplateEn),
    );
  }

  Future<void> saveContacts(List<EmergencyContact> list) async {
    await contactsRepo.saveAll(list);
    contacts = await contactsRepo.load();
    notifyListeners();
  }
}
