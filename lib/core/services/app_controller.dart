import 'package:flutter/foundation.dart';

import '../../features/emergency/data/contacts_repository.dart';
import '../../features/emergency/domain/emergency_models.dart';
import '../../features/emergency/domain/emergency_workflow.dart';
import '../../features/settings/data/settings_repository.dart';
import '../../features/settings/domain/app_settings.dart';
import 'session_controller.dart';

/// App-wide preferences and emergency contacts.
class AppController extends ChangeNotifier {
  AppController({required this.settingsRepo, required this.contactsRepo});

  final SettingsRepository settingsRepo;
  final ContactsRepository contactsRepo;
  SessionController? session;
  EmergencyWorkflow? emergency;

  AppSettings settings = const AppSettings();
  List<EmergencyContact> contacts = const [];

  Future<void> load() async {
    settings = await settingsRepo.load();
    contacts = await contactsRepo.load();
    _push();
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
