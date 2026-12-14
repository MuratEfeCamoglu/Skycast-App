import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Hava durumu kategorisi. İkon, renk, gradyan ve Türkçe etiket tek yerden gelir;
/// ekranlarda string `contains` ile durum tahmin edilmez.
enum WeatherCondition {
  clear,
  partlyCloudy,
  cloudy,
  rain,
  storm,
  snow,
  fog;

  /// OpenWeatherMap ikon kodundan (`01d`, `10n` …) kategori.
  factory WeatherCondition.fromOwmIcon(String icon) {
    final code = icon.length >= 2 ? icon.substring(0, 2) : icon;
    return switch (code) {
      '01' => clear,
      '02' || '03' => partlyCloudy,
      '04' => cloudy,
      '09' || '10' => rain,
      '11' => storm,
      '13' => snow,
      '50' => fog,
      _ => cloudy,
    };
  }

  /// Open-Meteo / WMO hava kodundan (0–99) kategori.
  factory WeatherCondition.fromWmo(int code) => switch (code) {
    0 => clear,
    1 || 2 => partlyCloudy,
    3 => cloudy,
    45 || 48 => fog,
    >= 51 && <= 67 || >= 80 && <= 82 => rain,
    >= 71 && <= 77 || 85 || 86 => snow,
    >= 95 && <= 99 => storm,
    _ => cloudy,
  };

  String label({bool isNight = false}) => switch (this) {
    clear => isNight ? 'Açık' : 'Güneşli',
    partlyCloudy => 'Parçalı Bulutlu',
    cloudy => 'Bulutlu',
    rain => 'Yağmurlu',
    storm => 'Fırtınalı',
    snow => 'Karlı',
    fog => 'Sisli',
  };

  IconData icon({bool isNight = false}) => switch (this) {
    clear => isNight ? LucideIcons.moon : LucideIcons.sun,
    partlyCloudy => isNight ? LucideIcons.cloudMoon : LucideIcons.cloudSun,
    cloudy => LucideIcons.cloud,
    rain => LucideIcons.cloudRain,
    storm => LucideIcons.cloudLightning,
    snow => LucideIcons.cloudSnow,
    fog => LucideIcons.cloudFog,
  };

  /// Açık zeminde ikon rengi.
  Color color({bool isNight = false}) => switch (this) {
    clear => isNight ? Colors.indigo.shade300 : Colors.orange.shade400,
    partlyCloudy => isNight ? Colors.indigo.shade200 : Colors.amber.shade400,
    cloudy => Colors.blueGrey.shade300,
    rain => Colors.blue.shade400,
    storm => Colors.purple.shade400,
    snow => Colors.lightBlue.shade300,
    fog => Colors.grey.shade400,
  };

  /// Hero kartlarının arka plan gradyanı.
  List<Color> gradient({bool isNight = false}) {
    if (isNight) return const [Color(0xFF0F172A), Color(0xFF1E3A8A)];
    return switch (this) {
      clear => const [Color(0xFF2563EB), Color(0xFF60A5FA)],
      partlyCloudy => const [Color(0xFF3B82F6), Color(0xFF93C5FD)],
      cloudy => const [Color(0xFF475569), Color(0xFF94A3B8)],
      rain => const [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
      storm => const [Color(0xFF312E81), Color(0xFF6D28D9)],
      snow => const [Color(0xFF0EA5E9), Color(0xFFBAE6FD)],
      fog => const [Color(0xFF64748B), Color(0xFFCBD5E1)],
    };
  }
}
