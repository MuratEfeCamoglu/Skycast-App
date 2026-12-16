import 'package:flutter/material.dart';

import 'weather_ambience.dart';

/// Uygulamanın renk, yarıçap, gölge ve tipografi değerleri.
/// Ekranlarda sabit `Color(0xFF…)`, `circular(22)` vb. yazmak yerine buradan alınır.
///
/// Renkler iOS sistem renklerinden (systemGroupedBackground, label,
/// secondaryLabel, systemBlue…) alınmıştır.
/// Bir renk takımı; açık ve karanlık iOS sistem renkleri.
class AppPalette {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.border,
    required this.separator,
    required this.textPrimary,
    required this.textSecondary,
    required this.primary,
    required this.primarySoft,
    required this.primarySoftBorder,
    required this.accentIcon,
    required this.mapLand,
    required this.mapEdge,
  });

  final Color background;
  final Color surface;
  final Color border;
  final Color separator;
  final Color textPrimary;
  final Color textSecondary;
  final Color primary;
  final Color primarySoft;
  final Color primarySoftBorder;
  final Color accentIcon;

  /// İlçe haritası dolgusu ve il dış hattı.
  final Color mapLand;
  final Color mapEdge;

  static const light = AppPalette(
    background: Color(0xFFF2F2F7),
    surface: Colors.white,
    border: Color(0xFFE5E5EA),
    separator: Color(0x4D3C3C43),
    textPrimary: Color(0xFF1C1C1E),
    textSecondary: Color(0xFF8A8A8E),
    primary: Color(0xFF007AFF),
    primarySoft: Color(0xFFE5F1FF),
    primarySoftBorder: Color(0xFFCCE4FF),
    accentIcon: Color(0xFF5AC8FA),
    mapLand: Color(0xFFF4F6F9),
    mapEdge: Color(0xFFB9C3CE),
  );

  static const dark = AppPalette(
    background: Color(0xFF000000),
    surface: Color(0xFF1C1C1E),
    border: Color(0xFF38383A),
    separator: Color(0x99545458),
    textPrimary: Colors.white,
    textSecondary: Color(0xFF98989F),
    primary: Color(0xFF0A84FF),
    primarySoft: Color(0xFF0B2541),
    primarySoftBorder: Color(0xFF15406B),
    accentIcon: Color(0xFF64D2FF),
    mapLand: Color(0xFF2C2C2E),
    mapEdge: Color(0xFF48484A),
  );
}

/// Ekranların okuduğu geçerli renkler.
///
/// shortcut: tek global palet; `MainShell` tema parlaklığına göre [palette]'i
/// değiştirir ve sayfa ağacını yeniden kurar (const widget'lar ve painter'lar
/// da yeni rengi alır). Alt ağaca özel tema gerekirse `ThemeExtension`'a geçin.
abstract final class AppColors {
  static AppPalette palette = AppPalette.light;

  static Color get background => palette.background;
  static Color get surface => palette.surface;
  static Color get border => palette.border;
  static Color get separator => palette.separator;
  static Color get textPrimary => palette.textPrimary;
  static Color get textSecondary => palette.textSecondary;
  static Color get primary => palette.primary;
  static Color get primarySoft => palette.primarySoft;
  static Color get primarySoftBorder => palette.primarySoftBorder;
  static Color get accentIcon => palette.accentIcon;
  static Color get mapLand => palette.mapLand;
  static Color get mapEdge => palette.mapEdge;
}

abstract final class AppRadius {
  static const double md = 12;
  static const double lg = 20;
  static const double pill = 999;

  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
}

abstract final class AppShadows {
  /// Beyaz kartların hafif gölgesi.
  static final List<BoxShadow> card = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 12,
      offset: const Offset(0, 2),
    ),
  ];

  /// Renkli/öne çıkan kartlar (hero, vurgulu öğe).
  static List<BoxShadow> raised(Color color) => [
    BoxShadow(
      color: color.withValues(alpha: 0.18),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
  ];
}

abstract final class AppText {
  static TextStyle get sectionTitle => TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.4,
  );

  /// Kart üst etiketleri: `RÜZGAR`, `NEM`.
  static TextStyle get overline => TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
    letterSpacing: 0.4,
  );

  static TextStyle get metricValue => TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.bold,
    color: AppColors.textPrimary,
  );

  static TextStyle get caption =>
      TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.3);
}

/// Kart dekorasyonu: iOS gruplu liste hücresi gibi beyaz, kenarlıksız, çok hafif gölgeli.
/// [border] verilirse (ör. vurgulu kart) ince kenarlık çizilir.
/// Kar yağarken üst kenarında kar birikir ([SnowCapDecoration]).
Decoration cardDecoration({Color? color, Color? border, bool shadow = true}) =>
    SnowCapDecoration(
      base: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: border == null ? null : Border.all(color: border),
        boxShadow: shadow ? AppShadows.card : null,
      ),
    );

ThemeData buildAppTheme(AppPalette c, Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: c.primary,
    brightness: brightness,
    surface: c.background,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    // iOS kaydırma fiziği (esneme) ve sayfa geçişleri her platformda.
    platform: TargetPlatform.iOS,
    splashFactory: NoSplash.splashFactory,
    colorScheme: scheme,
    // Zemini `MainShell` çizer (havaya göre renk tonu); sayfalar saydamdır.
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
        letterSpacing: -0.4,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),
    ),
  );
}
