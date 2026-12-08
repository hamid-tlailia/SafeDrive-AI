import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Colour palette. The dark values are sampled from the approved SafeDrive AI
/// reference design; the light values keep the same hues, darkened for
/// contrast on white. [brightness] is set by the app root before each build.
abstract final class AppColors {
  static bool _light = false;
  static bool get isLight => _light;
  static set brightness(Brightness b) => _light = b == Brightness.light;

  static Color _p(int dark, int light) => Color(_light ? light : dark);

  // Backgrounds (dark: deep navy / midnight blue).
  static Color get bgDeep => _p(0xFF040A18, 0xFFFFFFFF);
  static Color get bg => _p(0xFF071226, 0xFFF2F6FC);
  static Color get bgElevated => _p(0xFF0C1A35, 0xFFFFFFFF);
  static Color get card => _p(0xFF0E1D3B, 0xFFFFFFFF);
  static Color get cardHi => _p(0xFF13284D, 0xFFE4ECF7);
  static Color get border => _p(0xFF1F3A66, 0xFFC5D3E6);
  static Color get borderSoft => _p(0xFF172C50, 0xFFDCE5F1);

  // Accents.
  static Color get cyan => _p(0xFF22E4F2, 0xFF0A8FB0);
  static Color get turquoise => _p(0xFF1EF0C1, 0xFF0D8F7F);
  static Color get blue => _p(0xFF2F8CFF, 0xFF2563EB);
  static Color get green => _p(0xFF2BD96B, 0xFF15913F);
  static Color get greenDeep => _p(0xFF16A34A, 0xFF13803A);
  static Color get orange => _p(0xFFFF9A1F, 0xFFD96A00);
  static Color get orangeDeep => _p(0xFFF2700D, 0xFFB94F08);
  static Color get amber => _p(0xFFFFC23D, 0xFFA86B00);
  static Color get red => _p(0xFFFF3B3B, 0xFFD92626);
  static Color get redDeep => _p(0xFFC81E1E, 0xFFA81B1B);

  // Text.
  static Color get text => _p(0xFFF4F8FF, 0xFF0B1A33);
  static Color get textMuted => _p(0xFFA9BBD6, 0xFF43566F);
  static Color get textFaint => _p(0xFF6F84A6, 0xFF6A7C96);
}

/// `system` follows the phone (light → [light], dark → [navy]).
enum AppThemeVariant { system, navy, black, light }

extension AppThemeVariantX on AppThemeVariant {
  /// The concrete variant for the device's current [platform] brightness.
  AppThemeVariant resolve(Brightness platform) => this == AppThemeVariant.system
      ? (platform == Brightness.light ? AppThemeVariant.light : AppThemeVariant.navy)
      : this;
}

abstract final class AppTheme {
  static const fontFamily = 'IBMPlexSansArabic';

  /// [v] must be resolved (not `system`); AppColors.brightness must already
  /// match it.
  static ThemeData build(AppThemeVariant v) {
    final light = v == AppThemeVariant.light;
    final bg = v == AppThemeVariant.black ? Colors.black : AppColors.bg;
    final scheme = (light ? ColorScheme.light : ColorScheme.dark)(
      primary: AppColors.cyan,
      secondary: AppColors.turquoise,
      error: AppColors.red,
      surface: AppColors.card,
      onPrimary: AppColors.bgDeep,
      onSurface: AppColors.text,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: light ? Brightness.light : Brightness.dark,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: fontFamily,
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
      ),
      dividerColor: AppColors.borderSoft,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.bgDeep : AppColors.textMuted),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.cyan : AppColors.cardHi),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.cyan,
        thumbColor: AppColors.cyan,
        inactiveTrackColor: AppColors.cardHi,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.cyan, width: 1.4),
        ),
        labelStyle: TextStyle(color: AppColors.textMuted),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.bgElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.cardHi,
        contentTextStyle: TextStyle(fontFamily: fontFamily, color: AppColors.text),
        behavior: SnackBarBehavior.floating,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      }),
    );
  }
}
