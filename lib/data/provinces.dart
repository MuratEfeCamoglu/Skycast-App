import 'dart:math' as math;

import '../models/weather_models.dart';

/// Türkiye'nin 81 ili: plaka, ad ve il merkezinin koordinatı.
class Province {
  const Province(
    this.plate,
    this.name,
    this.lat,
    this.lon, [
    this.aliases = const [],
  ]);

  final int plate;
  final String name;
  final double lat;
  final double lon;

  /// Halk arasında / eski adlar ("Antep", "İçel", il merkezi adı).
  final List<String> aliases;

  String get plateCode => plate.toString().padLeft(2, '0');

  /// Uygulamaya gömülü il fotoğrafı.
  String get assetPath => 'assets/provinces/$plateCode.webp';

  @override
  String toString() => 'Province($plateCode $name)';
}

const provinces = <Province>[
  Province(1, 'Adana', 37.0000, 35.3213),
  Province(2, 'Adıyaman', 37.7648, 38.2786),
  Province(3, 'Afyonkarahisar', 38.7507, 30.5567, ['Afyon']),
  Province(4, 'Ağrı', 39.7191, 43.0503),
  Province(5, 'Amasya', 40.6499, 35.8353),
  Province(6, 'Ankara', 39.9334, 32.8597),
  Province(7, 'Antalya', 36.8969, 30.7133),
  Province(8, 'Artvin', 41.1828, 41.8183),
  Province(9, 'Aydın', 37.8560, 27.8416),
  Province(10, 'Balıkesir', 39.6484, 27.8826),
  Province(11, 'Bilecik', 40.1451, 29.9799),
  Province(12, 'Bingöl', 38.8847, 40.4983),
  Province(13, 'Bitlis', 38.4006, 42.1095),
  Province(14, 'Bolu', 40.7350, 31.6061),
  Province(15, 'Burdur', 37.7203, 30.2908),
  Province(16, 'Bursa', 40.1885, 29.0610),
  Province(17, 'Çanakkale', 40.1553, 26.4142),
  Province(18, 'Çankırı', 40.6013, 33.6134),
  Province(19, 'Çorum', 40.5506, 34.9556),
  Province(20, 'Denizli', 37.7765, 29.0864),
  Province(21, 'Diyarbakır', 37.9144, 40.2306),
  Province(22, 'Edirne', 41.6818, 26.5623),
  Province(23, 'Elazığ', 38.6810, 39.2264),
  Province(24, 'Erzincan', 39.7500, 39.5000),
  Province(25, 'Erzurum', 39.9000, 41.2700),
  Province(26, 'Eskişehir', 39.7767, 30.5206),
  Province(27, 'Gaziantep', 37.0662, 37.3833, ['Antep']),
  Province(28, 'Giresun', 40.9128, 38.3895),
  Province(29, 'Gümüşhane', 40.4386, 39.5086),
  Province(30, 'Hakkari', 37.5833, 43.7333, ['Hakkâri']),
  Province(31, 'Hatay', 36.2021, 36.1600, ['Antakya']),
  Province(32, 'Isparta', 37.7648, 30.5566),
  Province(33, 'Mersin', 36.8000, 34.6333, ['İçel']),
  Province(34, 'İstanbul', 41.0082, 28.9784),
  Province(35, 'İzmir', 38.4237, 27.1428),
  Province(36, 'Kars', 40.6167, 43.1000),
  Province(37, 'Kastamonu', 41.3887, 33.7827),
  Province(38, 'Kayseri', 38.7312, 35.4787),
  Province(39, 'Kırklareli', 41.7333, 27.2167),
  Province(40, 'Kırşehir', 39.1425, 34.1709),
  Province(41, 'Kocaeli', 40.8533, 29.8815, ['İzmit']),
  Province(42, 'Konya', 37.8667, 32.4833),
  Province(43, 'Kütahya', 39.4167, 29.9833),
  Province(44, 'Malatya', 38.3552, 38.3095),
  Province(45, 'Manisa', 38.6191, 27.4289),
  Province(46, 'Kahramanmaraş', 37.5858, 36.9371, ['Maraş']),
  Province(47, 'Mardin', 37.3212, 40.7245),
  Province(48, 'Muğla', 37.2153, 28.3636),
  Province(49, 'Muş', 38.9462, 41.7539),
  Province(50, 'Nevşehir', 38.6939, 34.6857),
  Province(51, 'Niğde', 37.9667, 34.6833),
  Province(52, 'Ordu', 40.9839, 37.8764),
  Province(53, 'Rize', 41.0201, 40.5234),
  Province(54, 'Sakarya', 40.6940, 30.4358, ['Adapazarı']),
  Province(55, 'Samsun', 41.2928, 36.3313),
  Province(56, 'Siirt', 37.9333, 41.9500),
  Province(57, 'Sinop', 42.0231, 35.1531),
  Province(58, 'Sivas', 39.7477, 37.0179),
  Province(59, 'Tekirdağ', 40.9833, 27.5167),
  Province(60, 'Tokat', 40.3167, 36.5500),
  Province(61, 'Trabzon', 41.0015, 39.7178),
  Province(62, 'Tunceli', 39.1079, 39.5401, ['Dersim']),
  Province(63, 'Şanlıurfa', 37.1591, 38.7969, ['Urfa']),
  Province(64, 'Uşak', 38.6823, 29.4082),
  Province(65, 'Van', 38.4891, 43.4089),
  Province(66, 'Yozgat', 39.8181, 34.8147),
  Province(67, 'Zonguldak', 41.4564, 31.7987),
  Province(68, 'Aksaray', 38.3687, 34.0370),
  Province(69, 'Bayburt', 40.2552, 40.2249),
  Province(70, 'Karaman', 37.1759, 33.2287),
  Province(71, 'Kırıkkale', 39.8468, 33.5153),
  Province(72, 'Batman', 37.8812, 41.1351),
  Province(73, 'Şırnak', 37.5164, 42.4611),
  Province(74, 'Bartın', 41.6344, 32.3375),
  Province(75, 'Ardahan', 41.1105, 42.7022),
  Province(76, 'Iğdır', 39.9237, 44.0450),
  Province(77, 'Yalova', 40.6500, 29.2667),
  Province(78, 'Karabük', 41.2061, 32.6204),
  Province(79, 'Kilis', 36.7184, 37.1212),
  Province(80, 'Osmaniye', 37.0742, 36.2478),
  Province(81, 'Düzce', 40.8438, 31.1565),
];

/// Türkçe karakterleri ASCII'ye indirger, küçültür, harf dışını atar.
/// "İSTANBUL", "Istanbul", "istanbul" → "istanbul"; "Şanlıurfa" → "sanliurfa".
String normalizeTr(String s) {
  const map = {
    'İ': 'i',
    'I': 'i',
    'ı': 'i',
    'Ş': 's',
    'ş': 's',
    'Ğ': 'g',
    'ğ': 'g',
    'Ü': 'u',
    'ü': 'u',
    'Ö': 'o',
    'ö': 'o',
    'Ç': 'c',
    'ç': 'c',
    'Â': 'a',
    'â': 'a',
    'Î': 'i',
    'î': 'i',
    'Û': 'u',
    'û': 'u',
  };
  final out = StringBuffer();
  for (final ch in s.split('')) {
    final c = (map[ch] ?? ch).toLowerCase();
    if (RegExp(r'[a-z]').hasMatch(c)) out.write(c);
  }
  return out.toString();
}

final Map<String, Province> _byKey = {
  for (final p in provinces) ...{
    normalizeTr(p.name): p,
    for (final a in p.aliases) normalizeTr(a): p,
  },
};

/// İsimden il: "Istanbul", "İSTANBUL", "Afyon", "Sanliurfa Province", "Rize ili".
Province? provinceByName(String name) {
  final cleaned = name
      .replaceAll(
        RegExp(r'\s+(ili|il|province|vilayeti)\s*$', caseSensitive: false),
        '',
      )
      .trim();
  return _byKey[normalizeTr(cleaned)];
}

/// Bir konumun ili. Yurt dışıysa null.
///
/// Sıra: ad → geocoding `state` (ilçe aramalarında il) → TR içindeyse en yakın il merkezi.
Province? provinceFor(GeoPlace place) {
  if (place.country.isNotEmpty && place.country != 'TR') return null;
  final match = provinceByName(place.name) ?? provinceByName(place.state);
  if (match != null || place.country != 'TR') return match;
  return provinces.reduce(
    (a, b) => _dist2(a, place.lat, place.lon) <= _dist2(b, place.lat, place.lon)
        ? a
        : b,
  );
}

double _dist2(Province p, double lat, double lon) {
  final dx = (p.lon - lon) * math.cos(lat * math.pi / 180);
  final dy = p.lat - lat;
  return dx * dx + dy * dy;
}

const _trAlphabet = 'abcçdefgğhıijklmnoöprsştuüvyzâîû';

/// Türk alfabesine göre karşılaştırma (Ç, Ğ, İ, Ö, Ş, Ü doğru yerde).
int trCompare(String a, String b) {
  int rank(String ch) {
    final i = _trAlphabet.indexOf(ch);
    return i < 0 ? 1000 + ch.codeUnitAt(0) : i;
  }

  String lower(String s) =>
      s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  final x = lower(a), y = lower(b);
  for (var i = 0; i < x.length && i < y.length; i++) {
    final d = rank(x[i]) - rank(y[i]);
    if (d != 0) return d;
  }
  return x.length - y.length;
}
