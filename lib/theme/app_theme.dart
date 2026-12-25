import 'package:flutter/material.dart';

class AppTheme {
  static ThemeData lightTheme() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFFE0578A),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFFFD9E6),
      onPrimaryContainer: Color(0xFF3E001E),
      secondary: Color(0xFF9C4D6D),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFFE6EE),
      onSecondaryContainer: Color(0xFF35081B),
      tertiary: Color(0xFFB55B7E),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFFFE4EE),
      onTertiaryContainer: Color(0xFF38091E),
      error: Color(0xFFC62828),
      onError: Colors.white,
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF410002),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF21171B),
      surfaceContainerHighest: Color(0xFFF7E8EE),
      onSurfaceVariant: Color(0xFF5A454E),
      outline: Color(0xFFE0C7D2),
      outlineVariant: Color(0xFFEFDCE4),
      shadow: Colors.black12,
      scrim: Colors.black54,
      inverseSurface: Color(0xFF312429),
      onInverseSurface: Color(0xFFF8EBF0),
      inversePrimary: Color(0xFFF48FB1),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFFFF7FA),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.6)),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
    );
  }

  static ThemeData darkTheme() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFFF48FB1),
      onPrimary: Color(0xFF4A0622),
      primaryContainer: Color(0xFF6B1D3E),
      onPrimaryContainer: Color(0xFFFFD9E6),
      secondary: Color(0xFFF7B2CA),
      onSecondary: Color(0xFF4E142B),
      secondaryContainer: Color(0xFF5E243B),
      onSecondaryContainer: Color(0xFFFFE6EE),
      tertiary: Color(0xFFF0A6C2),
      onTertiary: Color(0xFF491229),
      tertiaryContainer: Color(0xFF5B253B),
      onTertiaryContainer: Color(0xFFFFE4EE),
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      errorContainer: Color(0xFF7D1919),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: Color(0xFF1D1519),
      onSurface: Color(0xFFF2E6EB),
      surfaceContainerHighest: Color(0xFF2C2026),
      onSurfaceVariant: Color(0xFFC4B0B8),
      outline: Color(0xFF4B3840),
      outlineVariant: Color(0xFF392A31),
      shadow: Colors.black54,
      scrim: Colors.black87,
      inverseSurface: Color(0xFFF2E6EB),
      onInverseSurface: Color(0xFF1D1519),
      inversePrimary: Color(0xFFE0578A),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF150E12),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.7)),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
    );
  }

  static LicenseBadgeColors licenseStatusColors(
    Brightness brightness,
    LicenseVisualState state,
  ) {
    final isDark = brightness == Brightness.dark;
    return switch (state) {
      LicenseVisualState.active => isDark
          ? const LicenseBadgeColors(
              background: Color(0xFF1B3A24),
              selectedBackground: Color(0xFF254D30),
              foreground: Color(0xFFA5D6A7),
              border: Color(0xFF388E3C),
            )
          : const LicenseBadgeColors(
              background: Color(0xFFE8F5E9),
              selectedBackground: Color(0xFFC8E6C9),
              foreground: Color(0xFF1B5E20),
              border: Color(0xFFA5D6A7),
            ),
      LicenseVisualState.expiringSoon => isDark
          ? const LicenseBadgeColors(
              background: Color(0xFF13334C),
              selectedBackground: Color(0xFF1A4668),
              foreground: Color(0xFF90CAF9),
              border: Color(0xFF0288D1),
            )
          : const LicenseBadgeColors(
              background: Color(0xFFE1F5FE),
              selectedBackground: Color(0xFFB3E5FC),
              foreground: Color(0xFF01579B),
              border: Color(0xFF81D4FA),
            ),
      LicenseVisualState.expired => isDark
          ? const LicenseBadgeColors(
              background: Color(0xFF4A1818),
              selectedBackground: Color(0xFF632121),
              foreground: Color(0xFFEF9A9A),
              border: Color(0xFFD32F2F),
            )
          : const LicenseBadgeColors(
              background: Color(0xFFFFEBEE),
              selectedBackground: Color(0xFFFFCDD2),
              foreground: Color(0xFFB71C1C),
              border: Color(0xFFEF9A9A),
            ),
    };
  }
}

enum LicenseVisualState { active, expiringSoon, expired }

class LicenseBadgeColors {
  const LicenseBadgeColors({
    required this.background,
    required this.selectedBackground,
    required this.foreground,
    required this.border,
  });

  final Color background;
  final Color selectedBackground;
  final Color foreground;
  final Color border;
}
