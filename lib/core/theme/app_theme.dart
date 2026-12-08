import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Colour palette sampled from the approved SafeDrive AI reference design.
abstract final class AppColors {
  // Backgrounds (deep navy / midnight blue).
  static const bgDeep = Color(0xFF040A18);
  static const bg = Color(0xFF071226);
  static const bgElevated = Color(0xFF0C1A35);
  static const card = Color(0xFF0E1D3B);
  static const cardHi = Color(0xFF13284D);
  static const border = Color(0xFF1F3A66);
  static const borderSoft = Color(0xFF172C50);

  // Accents.
  static const cyan = Color(0xFF22E4F2);
  static const turquoise = Color(0xFF1EF0C1);
  static const blue = Color(0xFF2F8CFF);
  static const green = Color(0xFF2BD96B);
  static const greenDeep = Color(0xFF16A34A);
  static const orange = Color(0xFFFF9A1F);
  static const orangeDeep = Color(0xFFF2700D);
  static const amber = Color(0xFFFFC23D);
  static const red = Color(0xFFFF3B3B);
  static const redDeep = Color(0xFFC81E1E);

  // Text.
  static const text = Color(0xFFF4F8FF);
  static const textMuted = Color(0xFFA9BBD6);
  static const textFaint = Color(0xFF6F84A6);
}

enum AppThemeVariant { navy, black }

abstract final class AppTheme {
  static const fontFamily = 'IBMPlexSansArabic';

  static ThemeData build(AppThemeVariant v) {
    final bg = v == AppThemeVariant.black ? Colors.black : AppColors.bg;
    final scheme = const ColorScheme.dark(
      primary: AppColors.cyan,
      secondary: AppColors.turquoise,
      error: AppColors.red,
      surface: AppColors.card,
      onPrimary: AppColors.bgDeep,
      onSurface: AppColors.text,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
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
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.light,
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
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.cyan,
        thumbColor: AppColors.cyan,
        inactiveTrackColor: AppColors.cardHi,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.cyan, width: 1.4),
        ),
        labelStyle: const TextStyle(color: AppColors.textMuted),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.bgElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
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
