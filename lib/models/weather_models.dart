import 'dart:math' as math;

import '../core/formatters.dart';
import '../core/weather_condition.dart';

/// Coğrafi konum. Hava durumu sorguları isim yerine bununla (lat/lon) yapılır.
class GeoPlace {
  const GeoPlace({
    required this.name,
    required this.lat,
    required this.lon,
    this.country = '',
    this.state = '',
  });

  final String name;
  final double lat;
  final double lon;

  /// ISO ülke kodu (`TR`).
  final String country;

  /// İl / eyalet (geocoding `state`).
  final String state;

  /// Aynı yeri tanımak için: koordinatlar ~1 km hassasiyetle.
  String get id => '${lat.toStringAsFixed(2)},${lon.toStringAsFixed(2)}';

  Map<String, dynamic> toJson() => {
    'name': name,
    'lat': lat,
    'lon': lon,
    'country': country,
    'state': state,
  };

  factory GeoPlace.fromJson(Map<String, dynamic> j) => GeoPlace(
    name: j['name'] as String,
    lat: (j['lat'] as num).toDouble(),
    lon: (j['lon'] as num).toDouble(),
    country: j['country'] as String? ?? '',
    state: j['state'] as String? ?? '',
  );
}

class HourlyForecast {
  HourlyForecast({
    required this.time,
    required this.temp,
    required this.condition,
    this.isNight = false,
    this.rainChance = 0,
    this.feelsLike = 0,
  });

  /// `Şimdi` veya şehrin yerel saatiyle `15:00`.
  final String time;
  final int temp;
  final WeatherCondition condition;
  final bool isNight;
  final int rainChance;
  final int feelsLike;
}

class DailyForecast {
  DailyForecast({
    required this.day,
    required this.date,
    required this.high,
    required this.low,
    required this.condition,
    this.hours = const [],
    this.isTrend = false,
  });

  final String day;
  final String date;
  final int high;
  final int low;
  final WeatherCondition condition;

  /// O günün saat başı tahminleri (şehrin yerel saatiyle).
  final List<HourlyForecast> hours;

  /// Uzun vadeli (mevsimsel) eğilim: kesin tahmin değil, saatlik dökümü yok.
  final bool isTrend;
}

class WeatherData {
  WeatherData({
    required this.city,
    required this.lat,
    required this.lon,
    required this.temp,
    required this.condition,
    this.isNight = false,
    required this.humidity,
    required this.feelsLike,
    required this.windKmh,
    required this.windDeg,
    required this.pressureHpa,
    required this.visibilityKm,
    required this.uvIndex,
    required this.sunrise,
    required this.sunset,
    required this.timezoneOffset,
    required this.rainProbability,
    required this.high,
    required this.low,
    required this.hourly,
    required this.daily,
    this.source = 'OpenWeatherMap',
  });

  /// Verinin geldiği servis; ekranda atıf olarak gösterilir.
  final String source;

  final String city;
  final double lat;
  final double lon;
  final int temp;
  final WeatherCondition condition;
  final bool isNight;
  final int humidity;
  final int feelsLike;
  final double windKmh;
  final int windDeg;
  final int pressureHpa;

  /// API görüşü vermezse null.
  final double? visibilityKm;

  /// UV kaynağına ulaşılamazsa null.
  final int? uvIndex;

  /// UTC anlar; şehrin saatiyle göstermek için [timezoneOffset] eklenir.
  final DateTime sunrise;
  final DateTime sunset;
  final Duration timezoneOffset;

  final int rainProbability;
  final int high;
  final int low;
  final List<HourlyForecast> hourly;
  final List<DailyForecast> daily;

  String get windDirection => Fmt.windDirection(windDeg);

  /// Magnus formülüyle çiğ noktası (°C).
  double get dewPoint => dewPointC(temp.toDouble(), humidity);
}

/// Magnus–Tetens yaklaşımı (Alduchov & Eskridge katsayıları), -40…50 °C için ±0.4 °C.
double dewPointC(double tempC, int humidity) {
  const a = 17.625, b = 243.04;
  final rh = humidity.clamp(1, 100) / 100.0;
  final gamma = math.log(rh) + a * tempC / (b + tempC);
  return b * gamma / (a - gamma);
}

class SavedLocation {
  const SavedLocation({
    required this.place,
    this.temp,
    this.condition,
    this.isNight = false,
  });

  final GeoPlace place;

  /// Son başarılı yenilemedeki değerler; hiç yenilenmediyse null.
  final int? temp;
  final WeatherCondition? condition;
  final bool isNight;

  String get city => place.name;

  SavedLocation withWeather(WeatherData d) => SavedLocation(
    place: place,
    temp: d.temp,
    condition: d.condition,
    isNight: d.isNight,
  );

  Map<String, dynamic> toJson() => {
    'place': place.toJson(),
    if (temp != null) 'temp': temp,
    if (condition != null) 'condition': condition!.name,
    'isNight': isNight,
  };

  factory SavedLocation.fromJson(Map<String, dynamic> j) => SavedLocation(
    place: GeoPlace.fromJson(j['place'] as Map<String, dynamic>),
    temp: j['temp'] as int?,
    condition: WeatherCondition.values.asNameMap()[j['condition']],
    isNight: j['isNight'] as bool? ?? false,
  );
}

const istanbul = GeoPlace(
  name: 'İstanbul',
  lat: 41.0082,
  lon: 28.9784,
  country: 'TR',
  state: 'İstanbul',
);

/// İlk açılışta kayıtlı konum listesi.
const defaultSavedPlaces = [
  GeoPlace(
    name: 'Ankara',
    lat: 39.9334,
    lon: 32.8597,
    country: 'TR',
    state: 'Ankara',
  ),
  GeoPlace(
    name: 'İzmir',
    lat: 38.4237,
    lon: 27.1428,
    country: 'TR',
    state: 'İzmir',
  ),
  GeoPlace(
    name: 'Antalya',
    lat: 36.8969,
    lon: 30.7133,
    country: 'TR',
    state: 'Antalya',
  ),
];

/// API key yokken gösterilen örnek veri; tarihler [now]'a göre üretilir.
WeatherData buildMockWeather([DateTime? now]) {
  final n = now ?? DateTime.now();
  // 3 saatlik örnek değerler, saat başına yayılır (Şimdi + 24 saat).
  const temps = [22, 24, 25, 23, 20, 18, 17, 19, 21];
  const conds = [
    WeatherCondition.partlyCloudy,
    WeatherCondition.clear,
    WeatherCondition.clear,
    WeatherCondition.partlyCloudy,
    WeatherCondition.cloudy,
    WeatherCondition.rain,
    WeatherCondition.rain,
    WeatherCondition.cloudy,
    WeatherCondition.partlyCloudy,
  ];
  const rain = [0, 0, 10, 10, 30, 80, 90, 40, 10];
  final firstHour = DateTime(n.year, n.month, n.day, n.hour + 1);
  final hourly = [
    for (var i = 0; i <= 24; i++)
      HourlyForecast(
        time: i == 0
            ? 'Şimdi'
            : Fmt.hourMinute(firstHour.add(Duration(hours: i - 1))),
        temp: temps[i ~/ 3],
        condition: conds[i ~/ 3],
        rainChance: rain[i ~/ 3],
        feelsLike: temps[i ~/ 3] + 1,
      ),
  ];
  const highs = [26, 24, 22, 25, 27], lows = [18, 16, 15, 17, 18];
  const dailyConds = [
    WeatherCondition.partlyCloudy,
    WeatherCondition.rain,
    WeatherCondition.cloudy,
    WeatherCondition.clear,
    WeatherCondition.clear,
  ];
  final daily = [
    for (var i = 0; i < 5; i++)
      () {
        final d = n.add(Duration(days: i));
        return DailyForecast(
          day: i == 0 ? 'Bugün' : Fmt.weekday(d.weekday),
          date: Fmt.dayMonth(d),
          high: highs[i],
          low: lows[i],
          condition: dailyConds[i],
          hours: [
            for (var h = 0; h < 24; h++)
              HourlyForecast(
                time: Fmt.hourMinute(DateTime(2000, 1, 1, h)),
                // Gece en düşük, 15:00'te en yüksek.
                temp:
                    lows[i] +
                    (highs[i] - lows[i]) *
                        (12 - (h - 15).abs()).clamp(0, 12) ~/
                        12,
                condition: dailyConds[i],
                isNight: h < 6 || h >= 18,
              ),
          ],
        );
      }(),
  ];
  final midnight = DateTime(n.year, n.month, n.day);
  return WeatherData(
    city: istanbul.name,
    lat: istanbul.lat,
    lon: istanbul.lon,
    temp: 22,
    condition: WeatherCondition.partlyCloudy,
    humidity: 65,
    feelsLike: 23,
    windKmh: 18,
    windDeg: 315,
    pressureHpa: 1012,
    visibilityKm: 10,
    uvIndex: 4,
    sunrise: midnight.add(const Duration(hours: 7, minutes: 10)).toUtc(),
    sunset: midnight.add(const Duration(hours: 17, minutes: 40)).toUtc(),
    timezoneOffset: n.timeZoneOffset,
    rainProbability: 20,
    high: 26,
    low: 18,
    hourly: hourly,
    daily: daily,
  );
}
