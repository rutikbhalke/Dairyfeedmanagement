import 'package:flutter/material.dart';

import '../models/app_preferences.dart';

class AppThemePalette {
  const AppThemePalette({
    required this.preset,
    required this.primary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    this.secondaryLight = const Color(0xFF15803D),
    this.secondaryDark = const Color(0xFF4ADE80),
    required this.lightGradient,
    required this.scaffoldLight,
    required this.outerFrameLight,
    required this.outerBorderLight,
    required this.surfaceLowLight,
    required this.surfaceLight,
    required this.surfaceHighLight,
    required this.surfaceHighestLight,
    required this.outlineLight,
    required this.outlineVariantLight,
    required this.darkPrimary,
    required this.darkOnPrimary,
    required this.darkPrimaryContainer,
    required this.darkOnPrimaryContainer,
    required this.darkGradient,
    required this.scaffoldDark,
    required this.outerFrameDark,
    required this.outerBorderDark,
    required this.surfaceDark,
    required this.outlineDark,
    required this.outlineVariantDark,
    required this.pdfHexPrimary,
    required this.pdfHexSoft,
  });

  final AppThemePreset preset;
  final Color primary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color secondaryLight;
  final Color secondaryDark;
  final List<Color> lightGradient;
  final Color scaffoldLight;
  final Color outerFrameLight;
  final Color outerBorderLight;
  final Color surfaceLowLight;
  final Color surfaceLight;
  final Color surfaceHighLight;
  final Color surfaceHighestLight;
  final Color outlineLight;
  final Color outlineVariantLight;

  final Color darkPrimary;
  final Color darkOnPrimary;
  final Color darkPrimaryContainer;
  final Color darkOnPrimaryContainer;
  final List<Color> darkGradient;
  final Color scaffoldDark;
  final Color outerFrameDark;
  final Color outerBorderDark;
  final Color surfaceDark;
  final Color outlineDark;
  final Color outlineVariantDark;

  final String pdfHexPrimary;
  final String pdfHexSoft;
}

class AppTheme {
  static AppThemePreset activePreset = AppThemePreset.skyBlue;

  // Kept for backward compatibility across existing banner/badge call sites.
  static Color get brandEmerald => palette(activePreset).primary;

  static const Map<AppThemePreset, AppThemePalette> palettes = {
    AppThemePreset.skyBlue: AppThemePalette(
      preset: AppThemePreset.skyBlue,
      primary: Color(0xFF0284C7),
      primaryContainer: Color(0xFFE0F2FE),
      onPrimaryContainer: Color(0xFF082F49),
      lightGradient: [Color(0xFF0369A1), Color(0xFF0284C7), Color(0xFF0EA5E9)],
      scaffoldLight: Color(0xFFF1F7FC),
      outerFrameLight: Color(0xFFDCEBF7),
      outerBorderLight: Color(0xFFBDD7EC),
      surfaceLowLight: Color(0xFFF6FAFD),
      surfaceLight: Color(0xFFEDF4FA),
      surfaceHighLight: Color(0xFFE5EFF8),
      surfaceHighestLight: Color(0xFFDBE9F5),
      outlineLight: Color(0xFFBDD2E3),
      outlineVariantLight: Color(0xFFD5E4F0),
      darkPrimary: Color(0xFF38BDF8),
      darkOnPrimary: Color(0xFF082F49),
      darkPrimaryContainer: Color(0xFF0C4A6E),
      darkOnPrimaryContainer: Color(0xFFE0F2FE),
      darkGradient: [Color(0xFF0C4A6E), Color(0xFF075985), Color(0xFF0284C7)],
      scaffoldDark: Color(0xFF07131D),
      outerFrameDark: Color(0xFF040B11),
      outerBorderDark: Color(0xFF1A354B),
      surfaceDark: Color(0xFF0D1E2C),
      outlineDark: Color(0xFF21425B),
      outlineVariantDark: Color(0xFF173145),
      pdfHexPrimary: '#0284C7',
      pdfHexSoft: '#E0F2FE',
    ),
    AppThemePreset.emerald: AppThemePalette(
      preset: AppThemePreset.emerald,
      primary: Color(0xFF0F766E),
      primaryContainer: Color(0xFFCCFBF1),
      onPrimaryContainer: Color(0xFF042F2E),
      lightGradient: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF047857)],
      scaffoldLight: Color(0xFFF2F6F5),
      outerFrameLight: Color(0xFFE2ECEA),
      outerBorderLight: Color(0xFFC3D5D1),
      surfaceLowLight: Color(0xFFF6FAF9),
      surfaceLight: Color(0xFFEEF4F3),
      surfaceHighLight: Color(0xFFE7F0EE),
      surfaceHighestLight: Color(0xFFDFECE9),
      outlineLight: Color(0xFFC3D5D1),
      outlineVariantLight: Color(0xFFDAE6E3),
      darkPrimary: Color(0xFF2DD4BF),
      darkOnPrimary: Color(0xFF042F2E),
      darkPrimaryContainer: Color(0xFF115E59),
      darkOnPrimaryContainer: Color(0xFFCCFBF1),
      darkGradient: [Color(0xFF115E59), Color(0xFF0F766E), Color(0xFF065F46)],
      scaffoldDark: Color(0xFF0A1211),
      outerFrameDark: Color(0xFF060C0B),
      outerBorderDark: Color(0xFF213532),
      surfaceDark: Color(0xFF121F1E),
      outlineDark: Color(0xFF2D4542),
      outlineVariantDark: Color(0xFF213532),
      pdfHexPrimary: '#0F766E',
      pdfHexSoft: '#CCFBF1',
    ),
    AppThemePreset.royalIndigo: AppThemePalette(
      preset: AppThemePreset.royalIndigo,
      primary: Color(0xFF4338CA),
      primaryContainer: Color(0xFFE0E7FF),
      onPrimaryContainer: Color(0xFF1E1B4B),
      lightGradient: [Color(0xFF3730A3), Color(0xFF4338CA), Color(0xFF4F46E5)],
      scaffoldLight: Color(0xFFF3F4FC),
      outerFrameLight: Color(0xFFE2E5F6),
      outerBorderLight: Color(0xFFC7CEEB),
      surfaceLowLight: Color(0xFFF7F8FD),
      surfaceLight: Color(0xFFEEF0FA),
      surfaceHighLight: Color(0xFFE6E9F7),
      surfaceHighestLight: Color(0xFFDDE1F5),
      outlineLight: Color(0xFFC5CBE6),
      outlineVariantLight: Color(0xFFDADFF2),
      darkPrimary: Color(0xFF818CF8),
      darkOnPrimary: Color(0xFF1E1B4B),
      darkPrimaryContainer: Color(0xFF312E81),
      darkOnPrimaryContainer: Color(0xFFE0E7FF),
      darkGradient: [Color(0xFF312E81), Color(0xFF3730A3), Color(0xFF4338CA)],
      scaffoldDark: Color(0xFF0B0D1C),
      outerFrameDark: Color(0xFF060711),
      outerBorderDark: Color(0xFF25294B),
      surfaceDark: Color(0xFF13162B),
      outlineDark: Color(0xFF2E335B),
      outlineVariantDark: Color(0xFF222647),
      pdfHexPrimary: '#4338CA',
      pdfHexSoft: '#E0E7FF',
    ),
    AppThemePreset.berryRose: AppThemePalette(
      preset: AppThemePreset.berryRose,
      primary: Color(0xFFBE185D),
      primaryContainer: Color(0xFFFCE7F3),
      onPrimaryContainer: Color(0xFF500724),
      lightGradient: [Color(0xFF9D174D), Color(0xFFBE185D), Color(0xFFDB2777)],
      scaffoldLight: Color(0xFFFDF3F7),
      outerFrameLight: Color(0xFFF7E1EC),
      outerBorderLight: Color(0xFFE8C4D5),
      surfaceLowLight: Color(0xFFFEF7FA),
      surfaceLight: Color(0xFFFAEFF4),
      surfaceHighLight: Color(0xFFF5E6ED),
      surfaceHighestLight: Color(0xFFF0DCE6),
      outlineLight: Color(0xFFE3C4D3),
      outlineVariantLight: Color(0xFFEFDAE4),
      darkPrimary: Color(0xFFF472B6),
      darkOnPrimary: Color(0xFF500724),
      darkPrimaryContainer: Color(0xFF831843),
      darkOnPrimaryContainer: Color(0xFFFCE7F3),
      darkGradient: [Color(0xFF831843), Color(0xFF9D174D), Color(0xFFBE185D)],
      scaffoldDark: Color(0xFF170B12),
      outerFrameDark: Color(0xFF0E060B),
      outerBorderDark: Color(0xFF432133),
      surfaceDark: Color(0xFF23111B),
      outlineDark: Color(0xFF542B40),
      outlineVariantDark: Color(0xFF3E1E2E),
      pdfHexPrimary: '#BE185D',
      pdfHexSoft: '#FCE7F3',
    ),
    AppThemePreset.sunsetAmber: AppThemePalette(
      preset: AppThemePreset.sunsetAmber,
      primary: Color(0xFFC2410C),
      primaryContainer: Color(0xFFFFEDD5),
      onPrimaryContainer: Color(0xFF431407),
      lightGradient: [Color(0xFF9A3412), Color(0xFFC2410C), Color(0xFFEA580C)],
      scaffoldLight: Color(0xFFFDF6F0),
      outerFrameLight: Color(0xFFF6E7DA),
      outerBorderLight: Color(0xFFE7CCBA),
      surfaceLowLight: Color(0xFFFEF9F5),
      surfaceLight: Color(0xFFFAF1EA),
      surfaceHighLight: Color(0xFFF5E9DF),
      surfaceHighestLight: Color(0xFFF0E0D2),
      outlineLight: Color(0xFFE2CBB8),
      outlineVariantLight: Color(0xFFEEE0D3),
      darkPrimary: Color(0xFFFB923C),
      darkOnPrimary: Color(0xFF431407),
      darkPrimaryContainer: Color(0xFF7C2D12),
      darkOnPrimaryContainer: Color(0xFFFFEDD5),
      darkGradient: [Color(0xFF7C2D12), Color(0xFF9A3412), Color(0xFFC2410C)],
      scaffoldDark: Color(0xFF170E08),
      outerFrameDark: Color(0xFF0E0804),
      outerBorderDark: Color(0xFF452A1B),
      surfaceDark: Color(0xFF24160E),
      outlineDark: Color(0xFF573725),
      outlineVariantDark: Color(0xFF3E2618),
      pdfHexPrimary: '#C2410C',
      pdfHexSoft: '#FFEDD5',
    ),
    AppThemePreset.forestGreen: AppThemePalette(
      preset: AppThemePreset.forestGreen,
      primary: Color(0xFF15803D),
      primaryContainer: Color(0xFFDCFCE7),
      onPrimaryContainer: Color(0xFF052E16),
      lightGradient: [Color(0xFF166534), Color(0xFF15803D), Color(0xFF16A34A)],
      scaffoldLight: Color(0xFFF2F8F4),
      outerFrameLight: Color(0xFFE1EEE5),
      outerBorderLight: Color(0xFFC1D9C8),
      surfaceLowLight: Color(0xFFF6FBF8),
      surfaceLight: Color(0xFFEDF5F0),
      surfaceHighLight: Color(0xFFE5F0E9),
      surfaceHighestLight: Color(0xFFDCEBE1),
      outlineLight: Color(0xFFBFD4C6),
      outlineVariantLight: Color(0xFFD6E6DC),
      darkPrimary: Color(0xFF4ADE80),
      darkOnPrimary: Color(0xFF052E16),
      darkPrimaryContainer: Color(0xFF14532D),
      darkOnPrimaryContainer: Color(0xFFDCFCE7),
      darkGradient: [Color(0xFF14532D), Color(0xFF166534), Color(0xFF15803D)],
      scaffoldDark: Color(0xFF08140D),
      outerFrameDark: Color(0xFF040B07),
      outerBorderDark: Color(0xFF1E3B29),
      surfaceDark: Color(0xFF102217),
      outlineDark: Color(0xFF274A34),
      outlineVariantDark: Color(0xFF1B3525),
      pdfHexPrimary: '#15803D',
      pdfHexSoft: '#DCFCE7',
    ),
    // Mix / Dual-Tone Gradient Palettes
    AppThemePreset.oceanTeal: AppThemePalette(
      preset: AppThemePreset.oceanTeal,
      primary: Color(0xFF0369A1),
      primaryContainer: Color(0xFFE0F2FE),
      onPrimaryContainer: Color(0xFF082F49),
      secondaryLight: Color(0xFF0F766E),
      secondaryDark: Color(0xFF2DD4BF),
      lightGradient: [Color(0xFF0369A1), Color(0xFF0284C7), Color(0xFF0D9488)],
      scaffoldLight: Color(0xFFF0F8FA),
      outerFrameLight: Color(0xFFD8ECF2),
      outerBorderLight: Color(0xFFB5D6E0),
      surfaceLowLight: Color(0xFFF5FBFC),
      surfaceLight: Color(0xFFECF5F7),
      surfaceHighLight: Color(0xFFE3F0F3),
      surfaceHighestLight: Color(0xFFD8EAEE),
      outlineLight: Color(0xFFB6D3DB),
      outlineVariantLight: Color(0xFFD1E5EA),
      darkPrimary: Color(0xFF38BDF8),
      darkOnPrimary: Color(0xFF082F49),
      darkPrimaryContainer: Color(0xFF0C4A6E),
      darkOnPrimaryContainer: Color(0xFFE0F2FE),
      darkGradient: [Color(0xFF0C4A6E), Color(0xFF0E7490), Color(0xFF0F766E)],
      scaffoldDark: Color(0xFF06131A),
      outerFrameDark: Color(0xFF030B10),
      outerBorderDark: Color(0xFF173645),
      surfaceDark: Color(0xFF0C1F29),
      outlineDark: Color(0xFF1D4457),
      outlineVariantDark: Color(0xFF153240),
      pdfHexPrimary: '#0369A1',
      pdfHexSoft: '#CCFBF1',
    ),
    AppThemePreset.purpleCyan: AppThemePalette(
      preset: AppThemePreset.purpleCyan,
      primary: Color(0xFF6D28D9),
      primaryContainer: Color(0xFFEDE9FE),
      onPrimaryContainer: Color(0xFF2E1065),
      secondaryLight: Color(0xFF0891B2),
      secondaryDark: Color(0xFF22D3EE),
      lightGradient: [Color(0xFF5B21B6), Color(0xFF7C3AED), Color(0xFF0891B2)],
      scaffoldLight: Color(0xFFF5F3FC),
      outerFrameLight: Color(0xFFE5E0F7),
      outerBorderLight: Color(0xFFCCC2EE),
      surfaceLowLight: Color(0xFFF9F7FD),
      surfaceLight: Color(0xFFF0ECFA),
      surfaceHighLight: Color(0xFFE8E2F7),
      surfaceHighestLight: Color(0xFFDFD7F4),
      outlineLight: Color(0xFFC8BFE6),
      outlineVariantLight: Color(0xFFDDD7F2),
      darkPrimary: Color(0xFFA78BFA),
      darkOnPrimary: Color(0xFF2E1065),
      darkPrimaryContainer: Color(0xFF4C1D95),
      darkOnPrimaryContainer: Color(0xFFEDE9FE),
      darkGradient: [Color(0xFF4C1D95), Color(0xFF6D28D9), Color(0xFF0E7490)],
      scaffoldDark: Color(0xFF0D091B),
      outerFrameDark: Color(0xFF070511),
      outerBorderDark: Color(0xFF2D224E),
      surfaceDark: Color(0xFF16102B),
      outlineDark: Color(0xFF392B63),
      outlineVariantDark: Color(0xFF281E47),
      pdfHexPrimary: '#6D28D9',
      pdfHexSoft: '#EDE9FE',
    ),
    AppThemePreset.mangoBerry: AppThemePalette(
      preset: AppThemePreset.mangoBerry,
      primary: Color(0xFFEA580C),
      primaryContainer: Color(0xFFFFEDD5),
      onPrimaryContainer: Color(0xFF431407),
      secondaryLight: Color(0xFFBE185D),
      secondaryDark: Color(0xFFF472B6),
      lightGradient: [Color(0xFFEA580C), Color(0xFFE11D48), Color(0xFFBE185D)],
      scaffoldLight: Color(0xFFFDF5F3),
      outerFrameLight: Color(0xFFF7E2DD),
      outerBorderLight: Color(0xFFE9C6BE),
      surfaceLowLight: Color(0xFFFEF8F6),
      surfaceLight: Color(0xFFFAF0ED),
      surfaceHighLight: Color(0xFFF6E7E3),
      surfaceHighestLight: Color(0xFFF1DDD8),
      outlineLight: Color(0xFFE4C6BE),
      outlineVariantLight: Color(0xFFEFDCD7),
      darkPrimary: Color(0xFFFB923C),
      darkOnPrimary: Color(0xFF431407),
      darkPrimaryContainer: Color(0xFF9A3412),
      darkOnPrimaryContainer: Color(0xFFFFEDD5),
      darkGradient: [Color(0xFF9A3412), Color(0xFFBE123C), Color(0xFF831843)],
      scaffoldDark: Color(0xFF180C0E),
      outerFrameDark: Color(0xFF0E0708),
      outerBorderDark: Color(0xFF472128),
      surfaceDark: Color(0xFF261216),
      outlineDark: Color(0xFF5A2B34),
      outlineVariantDark: Color(0xFF401E24),
      pdfHexPrimary: '#EA580C',
      pdfHexSoft: '#FCE7F3',
    ),
    AppThemePreset.midnightGold: AppThemePalette(
      preset: AppThemePreset.midnightGold,
      primary: Color(0xFF1E3A5F),
      primaryContainer: Color(0xFFDBEAFE),
      onPrimaryContainer: Color(0xFF0F172A),
      secondaryLight: Color(0xFFB45309),
      secondaryDark: Color(0xFFFBBF24),
      lightGradient: [Color(0xFF0F172A), Color(0xFF1E3A5F), Color(0xFFB45309)],
      scaffoldLight: Color(0xFFF4F6F9),
      outerFrameLight: Color(0xFFE2E8F0),
      outerBorderLight: Color(0xFFC4CFDD),
      surfaceLowLight: Color(0xFFF8F9FB),
      surfaceLight: Color(0xFFEEF2F6),
      surfaceHighLight: Color(0xFFE6ECF2),
      surfaceHighestLight: Color(0xFFDBE4EE),
      outlineLight: Color(0xFFC2CDDA),
      outlineVariantLight: Color(0xFFD8E0E9),
      darkPrimary: Color(0xFFFBBF24),
      darkOnPrimary: Color(0xFF451A03),
      darkPrimaryContainer: Color(0xFF1E293B),
      darkOnPrimaryContainer: Color(0xFFFEF3C7),
      darkGradient: [Color(0xFF0F172A), Color(0xFF1E3A5F), Color(0xFF92400E)],
      scaffoldDark: Color(0xFF090E16),
      outerFrameDark: Color(0xFF05080D),
      outerBorderDark: Color(0xFF243247),
      surfaceDark: Color(0xFF111A27),
      outlineDark: Color(0xFF2D3F59),
      outlineVariantDark: Color(0xFF1F2D42),
      pdfHexPrimary: '#1E3A5F',
      pdfHexSoft: '#FEF3C7',
    ),
    AppThemePreset.emeraldLime: AppThemePalette(
      preset: AppThemePreset.emeraldLime,
      primary: Color(0xFF047857),
      primaryContainer: Color(0xFFD1FAE5),
      onPrimaryContainer: Color(0xFF022C22),
      secondaryLight: Color(0xFF4D7C0F),
      secondaryDark: Color(0xFFA3E635),
      lightGradient: [Color(0xFF065F46), Color(0xFF059669), Color(0xFF65A30D)],
      scaffoldLight: Color(0xFFF3F9F4),
      outerFrameLight: Color(0xFFE0EFE2),
      outerBorderLight: Color(0xFFBFD9C3),
      surfaceLowLight: Color(0xFFF7FBF8),
      surfaceLight: Color(0xFFEDF6EE),
      surfaceHighLight: Color(0xFFE4F1E6),
      surfaceHighestLight: Color(0xFFD9ECDC),
      outlineLight: Color(0xFFBDD5C0),
      outlineVariantLight: Color(0xFFD4E6D7),
      darkPrimary: Color(0xFF34D399),
      darkOnPrimary: Color(0xFF022C22),
      darkPrimaryContainer: Color(0xFF064E3B),
      darkOnPrimaryContainer: Color(0xFFD1FAE5),
      darkGradient: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF3F6212)],
      scaffoldDark: Color(0xFF07150F),
      outerFrameDark: Color(0xFF040C08),
      outerBorderDark: Color(0xFF1B3D2C),
      surfaceDark: Color(0xFF0E2319),
      outlineDark: Color(0xFF234D39),
      outlineVariantDark: Color(0xFF193829),
      pdfHexPrimary: '#047857',
      pdfHexSoft: '#ECFCCB',
    ),
    AppThemePreset.plumRose: AppThemePalette(
      preset: AppThemePreset.plumRose,
      primary: Color(0xFF6B21A8),
      primaryContainer: Color(0xFFF3E8FF),
      onPrimaryContainer: Color(0xFF3B0764),
      secondaryLight: Color(0xFFE11D48),
      secondaryDark: Color(0xFFFB7185),
      lightGradient: [Color(0xFF581C87), Color(0xFF9333EA), Color(0xFFE11D48)],
      scaffoldLight: Color(0xFFF9F3FB),
      outerFrameLight: Color(0xFFEDE0F4),
      outerBorderLight: Color(0xFFD9C0E8),
      surfaceLowLight: Color(0xFFFCF7FD),
      surfaceLight: Color(0xFFF5ECF9),
      surfaceHighLight: Color(0xFFEEE1F5),
      surfaceHighestLight: Color(0xFFE6D5F0),
      outlineLight: Color(0xFFD3BBE2),
      outlineVariantLight: Color(0xFFE5D4EF),
      darkPrimary: Color(0xFFC084FC),
      darkOnPrimary: Color(0xFF3B0764),
      darkPrimaryContainer: Color(0xFF581C87),
      darkOnPrimaryContainer: Color(0xFFF3E8FF),
      darkGradient: [Color(0xFF581C87), Color(0xFF7E22CE), Color(0xFFBE123C)],
      scaffoldDark: Color(0xFF13091B),
      outerFrameDark: Color(0xFF0B0511),
      outerBorderDark: Color(0xFF3B1F4E),
      surfaceDark: Color(0xFF1E1029),
      outlineDark: Color(0xFF4C2863),
      outlineVariantDark: Color(0xFF361C47),
      pdfHexPrimary: '#6B21A8',
      pdfHexSoft: '#FFE4E6',
    ),
  };

  static AppThemePalette palette([AppThemePreset? preset]) =>
      palettes[preset ?? activePreset] ?? palettes[AppThemePreset.skyBlue]!;

  static LinearGradient heroGradient(
    Brightness brightness, [
    AppThemePreset? preset,
  ]) {
    final p = palette(preset);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: brightness == Brightness.dark ? p.darkGradient : p.lightGradient,
    );
  }

  static ({Color background, Color border}) outerFrameColors(
    Brightness brightness, [
    AppThemePreset? preset,
  ]) {
    final p = palette(preset);
    return brightness == Brightness.dark
        ? (background: p.outerFrameDark, border: p.outerBorderDark)
        : (background: p.outerFrameLight, border: p.outerBorderLight);
  }

  static ThemeData lightTheme([AppThemePreset preset = AppThemePreset.skyBlue]) {
    final p = palette(preset);
    final scheme = ColorScheme(
      brightness: Brightness.light,
      primary: p.primary,
      onPrimary: Colors.white,
      primaryContainer: p.primaryContainer,
      onPrimaryContainer: p.onPrimaryContainer,
      secondary: p.secondaryLight,
      onSecondary: Colors.white,
      secondaryContainer: Color.alphaBlend(
        p.secondaryLight.withValues(alpha: 0.14),
        Colors.white,
      ),
      onSecondaryContainer: Color.alphaBlend(
        Colors.black.withValues(alpha: 0.52),
        p.secondaryLight,
      ),
      tertiary: const Color(0xFFB45309),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFFEF3C7),
      onTertiaryContainer: const Color(0xFF451A03),
      error: const Color(0xFFBE123C),
      onError: Colors.white,
      errorContainer: const Color(0xFFFFE4E6),
      onErrorContainer: const Color(0xFF4C0519),
      surface: Colors.white,
      onSurface: const Color(0xFF0F172A),
      surfaceContainerLow: p.surfaceLowLight,
      surfaceContainer: p.surfaceLight,
      surfaceContainerHigh: p.surfaceHighLight,
      surfaceContainerHighest: p.surfaceHighestLight,
      onSurfaceVariant: const Color(0xFF475569),
      outline: p.outlineLight,
      outlineVariant: p.outlineVariantLight,
      shadow: const Color(0x140F172A),
      scrim: Colors.black54,
      inverseSurface: const Color(0xFF1E293B),
      onInverseSurface: const Color(0xFFF1F5F9),
      inversePrimary: p.darkPrimary,
    );
    return _buildTheme(scheme, scaffoldBg: p.scaffoldLight);
  }

  static ThemeData darkTheme([AppThemePreset preset = AppThemePreset.skyBlue]) {
    final p = palette(preset);
    final scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: p.darkPrimary,
      onPrimary: p.darkOnPrimary,
      primaryContainer: p.darkPrimaryContainer,
      onPrimaryContainer: p.darkOnPrimaryContainer,
      secondary: p.secondaryDark,
      onSecondary: const Color(0xFF07131D),
      secondaryContainer: Color.alphaBlend(
        p.secondaryDark.withValues(alpha: 0.22),
        p.surfaceDark,
      ),
      onSecondaryContainer: Color.alphaBlend(
        Colors.white.withValues(alpha: 0.85),
        p.secondaryDark,
      ),
      tertiary: const Color(0xFFFBBF24),
      onTertiary: const Color(0xFF451A03),
      tertiaryContainer: const Color(0xFF78350F),
      onTertiaryContainer: const Color(0xFFFEF3C7),
      error: const Color(0xFFFB7185),
      onError: const Color(0xFF4C0519),
      errorContainer: const Color(0xFF881337),
      onErrorContainer: const Color(0xFFFFE4E6),
      surface: p.surfaceDark,
      onSurface: const Color(0xFFEAF2F8),
      surfaceContainerLow: Color.alphaBlend(
        Colors.white.withValues(alpha: 0.03),
        p.surfaceDark,
      ),
      surfaceContainer: Color.alphaBlend(
        Colors.white.withValues(alpha: 0.05),
        p.surfaceDark,
      ),
      surfaceContainerHigh: Color.alphaBlend(
        Colors.white.withValues(alpha: 0.08),
        p.surfaceDark,
      ),
      surfaceContainerHighest: Color.alphaBlend(
        Colors.white.withValues(alpha: 0.11),
        p.surfaceDark,
      ),
      onSurfaceVariant: const Color(0xFF9FB3C4),
      outline: p.outlineDark,
      outlineVariant: p.outlineVariantDark,
      shadow: Colors.black54,
      scrim: Colors.black87,
      inverseSurface: const Color(0xFFEAF2F8),
      onInverseSurface: p.surfaceDark,
      inversePrimary: p.primary,
    );
    return _buildTheme(scheme, scaffoldBg: p.scaffoldDark);
  }

  static ThemeData _buildTheme(
    ColorScheme scheme, {
    required Color scaffoldBg,
  }) {
    final isDark = scheme.brightness == Brightness.dark;
    final radius14 = BorderRadius.circular(14);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: isDark ? 0 : 0.8,
        shadowColor: scheme.shadow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: isDark ? 0.9 : 0.85),
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        shape: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.8),
            width: 1,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        elevation: isDark ? 0 : 4,
        shadowColor: scheme.shadow,
        surfaceTintColor: Colors.transparent,
        height: 68,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: scheme.primary, size: 22);
          }
          return IconThemeData(color: scheme.onSurfaceVariant, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.0,
            overflow: TextOverflow.ellipsis,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: radius14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size(0, 44),
          side: BorderSide(color: scheme.outline),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: radius14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? scheme.surfaceContainerLow
            : scheme.surfaceContainerLow.withValues(alpha: 0.7),
        border: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius14,
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(
          color: scheme.onInverseSurface,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.9),
        thickness: 1,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outline),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return scheme.primaryContainer;
            }
            return scheme.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return scheme.onPrimaryContainer;
            }
            return scheme.onSurfaceVariant;
          }),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: scheme.primary,
        headerForegroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: BorderSide(color: scheme.outlineVariant),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
      ),
      listTileTheme: ListTileThemeData(
        horizontalTitleGap: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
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

  /// Stock bar colors: uses the active theme color while stock is above alert
  /// threshold, switching to red strictly when stock hits or falls below it.
  static StockBarColors stockStatusColors(
    ColorScheme scheme, {
    required bool isLowStock,
  }) {
    final isDark = scheme.brightness == Brightness.dark;
    if (isLowStock) {
      return isDark
          ? const StockBarColors(
              barFill: Color(0xFFF87171),
              text: Color(0xFFFCA5A5),
              badgeBackground: Color(0xFF450A0A),
              badgeForeground: Color(0xFFFECACA),
            )
          : const StockBarColors(
              barFill: Color(0xFFDC2626),
              text: Color(0xFFB91C1C),
              badgeBackground: Color(0xFFFEE2E2),
              badgeForeground: Color(0xFF991B1B),
            );
    }
    return StockBarColors(
      barFill: scheme.primary,
      text: scheme.primary,
      badgeBackground: scheme.primaryContainer,
      badgeForeground: scheme.onPrimaryContainer,
    );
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

class StockBarColors {
  const StockBarColors({
    required this.barFill,
    required this.text,
    required this.badgeBackground,
    required this.badgeForeground,
  });

  final Color barFill;
  final Color text;
  final Color badgeBackground;
  final Color badgeForeground;
}
