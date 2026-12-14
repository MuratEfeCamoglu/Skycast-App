import 'package:flutter/material.dart';

/// Uygulamanın renk, yarıçap, gölge ve tipografi değerleri.
/// Ekranlarda sabit `Color(0xFF…)`, `circular(22)` vb. yazmak yerine buradan alınır.
///
/// Renkler iOS sistem renklerinden (systemGroupedBackground, label,
/// secondaryLabel, systemBlue…) alınmıştır.
abstract final class AppColors {
  static const background = Color(0xFFF2F2F7);
  static const surface = Colors.white;
  static const border = Color(0xFFE5E5EA);
  static const separator = Color(0x4D3C3C43);
  static const textPrimary = Color(0xFF1C1C1E);
  static const textSecondary = Color(0xFF8A8A8E);
  static const primary = Color(0xFF007AFF);
  static const primarySoft = Color(0xFFE5F1FF);
  static const primarySoftBorder = Color(0xFFCCE4FF);
  static const accentIcon = Color(0xFF5AC8FA);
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
  static const sectionTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    letterSpacing: -0.4,
  );

  /// Kart üst etiketleri: `RÜZGAR`, `NEM`.
  static const overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
    letterSpacing: 0.4,
  );

  static const metricValue = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.bold,
    color: AppColors.textPrimary,
  );

  static const caption = TextStyle(
    fontSize: 11,
    color: AppColors.textSecondary,
    height: 1.3,
  );
}

/// Kart dekorasyonu: iOS gruplu liste hücresi gibi beyaz, kenarlıksız, çok hafif gölgeli.
/// [border] verilirse (ör. vurgulu kart) ince kenarlık çizilir.
BoxDecoration cardDecoration({
  Color color = AppColors.surface,
  Color? border,
  bool shadow = true,
}) => BoxDecoration(
  color: color,
  borderRadius: AppRadius.lgAll,
  border: border == null ? null : Border.all(color: border),
  boxShadow: shadow ? AppShadows.card : null,
);

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    surface: AppColors.background,
  );
  return ThemeData(
    useMaterial3: true,
    // iOS kaydırma fiziği (esneme) ve sayfa geçişleri her platformda.
    platform: TargetPlatform.iOS,
    splashFactory: NoSplash.splashFactory,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background.withValues(alpha: 0.85),
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
        letterSpacing: -0.4,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      elevation: 0,
      indicatorColor: AppColors.primarySoftBorder,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),
    ),
  );
}
