import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safedrive_ai/core/theme/app_theme.dart';
import 'package:safedrive_ai/features/settings/domain/app_settings.dart';

void main() {
  test('automatic theme follows the phone', () {
    expect(AppThemeVariant.system.resolve(Brightness.light), AppThemeVariant.light);
    expect(AppThemeVariant.system.resolve(Brightness.dark), AppThemeVariant.navy);
    expect(AppThemeVariant.black.resolve(Brightness.light), AppThemeVariant.black);
  });

  test('default is automatic; old stored theme key is ignored; choice persists', () {
    expect(const AppSettings().theme, AppThemeVariant.system);
    final m = Map<String, Object>.from(const AppSettings().toMap())
      ..remove('theme2')
      ..['theme'] = 'navy';
    expect(AppSettings.fromMap(m).theme, AppThemeVariant.system);
    final saved = const AppSettings().copyWith(theme: AppThemeVariant.light).toMap();
    expect(AppSettings.fromMap(saved).theme, AppThemeVariant.light);
    expect(AppSettings.fromMap({'theme2': 'bogus'}).theme, AppThemeVariant.system);
  });

  test('palette switches with brightness', () {
    AppColors.brightness = Brightness.light;
    final light = AppColors.text;
    AppColors.brightness = Brightness.dark;
    expect(AppColors.text, isNot(light));
    expect(AppColors.text, const Color(0xFFF4F8FF)); // approved dark design value
  });
}
