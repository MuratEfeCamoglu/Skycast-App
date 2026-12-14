import 'package:flutter/material.dart';

/// Uygulamanın renk, yarıçap, gölge ve tipografi değerleri.
/// Ekranlarda sabit `Color(0xFF…)`, `circular(22)` vb. yazmak yerine buradan alınır.
abstract final class AppColors {
  static const background = Color(0xFFF5F7FA);
  static const surface = Colors.white;
  static const border = Color(0xFFF3F4F6);
  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);
  static const primary = Color(0xFF2563EB);
  static const primarySoft = Color(0xFFEFF6FF);
  static const primarySoftBorder = Color(0xFFDBEAFE);
  static const accentIcon = Color(0xFF60A5FA);
}

abstract final class AppRadius {
  static const double md = 16;
  static const double lg = 24;
  static const double pill = 999;

  static final BorderRadius mdAll = BorderRadius.circular(md);
  static final BorderRadius lgAll = BorderRadius.circular(lg);
}

abstract final class AppShadows {
  /// Beyaz kartların hafif gölgesi.
  static final List<BoxShadow> card = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.03),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  /// Renkli/öne çıkan kartlar (hero, vurgulu öğe).
  static List<BoxShadow> raised(Color color) => [
    BoxShadow(
      color: color.withValues(alpha: 0.25),
      blurRadius: 20,
      offset: const Offset(0, 8),
    ),
  ];
}

abstract final class AppText {
  static const sectionTitle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w900,
    color: AppColors.textPrimary,
    letterSpacing: -0.5,
  );

  /// Kart üst etiketleri: `RÜZGAR`, `NEM`.
  static const overline = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.bold,
    color: AppColors.textSecondary,
    letterSpacing: 1.0,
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

/// Kart dekorasyonu: beyaz zemin, ince kenarlık, hafif gölge.
BoxDecoration cardDecoration({
  Color color = AppColors.surface,
  Color border = AppColors.border,
  bool shadow = true,
}) => BoxDecoration(
  color: color,
  borderRadius: AppRadius.lgAll,
  border: Border.all(color: border),
  boxShadow: shadow ? AppShadows.card : null,
);

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    surface: AppColors.background,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.white.withValues(alpha: 0.9),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary,
        letterSpacing: -0.5,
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
