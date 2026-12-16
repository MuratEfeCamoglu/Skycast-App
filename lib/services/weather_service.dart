import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../core/formatters.dart';
import '../core/weather_condition.dart';
import '../core/weather_exception.dart';
import '../models/weather_models.dart';

class WeatherService {
  WeatherService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      _apiKey = apiKey ?? _envApiKey;

  // Derleme sırasında verilir: --dart-define-from-file=dart_defines.json
  static const String _envApiKey = String.fromEnvironment('OWM_API_KEY');
  static const String _owmHost = 'api.openweathermap.org';
  static const String _meteoHost = 'api.open-meteo.com';
  static const String _geoHost = 'geocoding-api.open-meteo.com';
  static const String _seasonalHost = 'seasonal-api.open-meteo.com';
  static const Duration _timeout = Duration(seconds: 10);

  final http.Client _client;
  final String _apiKey;

  /// Geçerli bir key var mı? Örnek dosyadaki yer tutucu da "yok" sayılır.
  bool get hasApiKey => _apiKey.isNotEmpty && !_apiKey.startsWith('BURAYA');

  /// İsimden konum adayları. Bulunamazsa [CityNotFoundException].
  ///
  /// Anahtar yoksa ya da OWM reddederse (henüz etkinleşmemiş anahtar: 401)
  /// anahtarsız Open-Meteo kullanılır.
  Future<List<GeoPlace>> searchPlaces(String query) async {
    if (!hasApiKey) return _searchOpenMeteo(query);
    try {
      return await _searchOwm(query);
    } on UnauthorizedException {
      return _searchOpenMeteo(query);
    }
  }

  Future<List<GeoPlace>> _searchOwm(String query) async {
    final json =
        await _get(
              Uri.https(_owmHost, '/geo/1.0/direct', {
                'q': query,
                'limit': '5',
                'appid': _apiKey,
              }),
              notFoundName: query,
            )
            as List<dynamic>;
    final places = <String, GeoPlace>{};
    for (final item in json.cast<Map<String, dynamic>>()) {
      final localNames = item['local_names'] as Map<String, dynamic>?;
      final place = GeoPlace(
        name: (localNames?['tr'] as String?) ?? item['name'] as String,
        lat: (item['lat'] as num).toDouble(),
        lon: (item['lon'] as num).toDouble(),
        country: item['country'] as String? ?? '',
        state: item['state'] as String? ?? '',
      );
      places.putIfAbsent(place.id, () => place);
    }
    if (places.isEmpty) throw CityNotFoundException(query);
    return places.values.toList();
  }

  Future<List<GeoPlace>> _searchOpenMeteo(String query) async {
    final json =
        await _get(
              Uri.https(_geoHost, '/v1/search', {
                'name': query,
                'count': '5',
                'language': 'tr',
              }),
              notFoundName: query,
            )
            as Map<String, dynamic>;
    final places = <String, GeoPlace>{};
    for (final item
        in (json['results'] as List? ?? const [])
            .cast<Map<String, dynamic>>()) {
      final place = GeoPlace(
        name: item['name'] as String,
        lat: (item['latitude'] as num).toDouble(),
        lon: (item['longitude'] as num).toDouble(),
        country: item['country_code'] as String? ?? '',
        state: item['admin1'] as String? ?? '',
      );
      places.putIfAbsent(place.id, () => place);
    }
    if (places.isEmpty) throw CityNotFoundException(query);
    return places.values.toList();
  }

  /// Konumun güncel durumu, saat başı tahmini, 30 günlük tahmini ve UV indeksi.
  ///
  /// Tahmin her zaman anahtarsız Open-Meteo'dan gelir: OWM'nin ücretsiz planı
  /// yalnızca 3 saatlik ve 5 günlük veri verir.
  Future<WeatherData> fetchWeather(GeoPlace place) => _fetchOpenMeteo(place);

  /// Birden çok noktanın anlık sıcaklığı ve durumu, tek Open-Meteo isteğiyle
  /// (ilçe listesi için). Sıra [places] ile aynıdır.
  Future<List<CurrentBrief>> fetchCurrentMany(List<GeoPlace> places) async {
    if (places.isEmpty) return const [];
    final json = await _get(
      Uri.https(_meteoHost, '/v1/forecast', {
        'latitude': places.map((p) => p.lat.toStringAsFixed(4)).join(','),
        'longitude': places.map((p) => p.lon.toStringAsFixed(4)).join(','),
        'current': 'temperature_2m,weather_code,is_day',
        'timezone': 'auto',
      }),
    );
    // Tek konumda nesne, birden çokta liste döner.
    final list = json is List ? json : [json];
    return [
      for (final item in list.cast<Map<String, dynamic>>())
        CurrentBrief.fromOpenMeteo(item['current'] as Map<String, dynamic>),
    ];
  }

  Future<WeatherData> _fetchOpenMeteo(GeoPlace place) async {
    final results = await Future.wait([
      _get(
        Uri.https(_meteoHost, '/v1/forecast', {
          'latitude': '${place.lat}',
          'longitude': '${place.lon}',
          'current':
              'temperature_2m,relative_humidity_2m,apparent_temperature,'
              'is_day,weather_code,pressure_msl,wind_speed_10m,'
              'wind_direction_10m,uv_index,visibility',
          'hourly':
              'temperature_2m,apparent_temperature,weather_code,'
              'precipitation_probability,is_day',
          'daily':
              'weather_code,temperature_2m_max,temperature_2m_min,'
              'sunrise,sunset',
          'timezone': 'auto',
          'forecast_days': '$forecastDays',
        }),
        notFoundName: place.name,
      ),
      _fetchSeasonal(place),
    ]);
    return parseOpenMeteo(
      place: place,
      json: results[0] as Map<String, dynamic>,
      seasonal: results[1] as Map<String, dynamic>?,
    );
  }

  /// Open-Meteo'nun kesin tahmini en fazla 16 gün.
  static const forecastDays = 16;

  /// Aylık görünüm: 16 günden sonrası uzun vadeli (mevsimsel) modelden.
  static const monthDays = 30;

  /// 17–30. günler için mevsimsel topluluk tahmini. Başarısız olursa
  /// hava durumunu engellemez, null döner (liste 16 günde kalır).
  Future<Map<String, dynamic>?> _fetchSeasonal(GeoPlace place) async {
    try {
      return await _get(
            Uri.https(_seasonalHost, '/v1/seasonal', {
              'latitude': '${place.lat}',
              'longitude': '${place.lon}',
              'daily': 'temperature_2m_max,temperature_2m_min,weather_code',
              'timezone': 'auto',
              'forecast_days': '$monthDays',
            }),
          )
          as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// GET atar, JSON gövdesini döner; hataları [WeatherException]'a çevirir.
  Future<dynamic> _get(Uri url, {String? notFoundName}) async {
    final http.Response response;
    try {
      response = await _client.get(url).timeout(_timeout);
    } on TimeoutException {
      throw const NetworkException();
    } on SocketException {
      throw const NetworkException();
    } on http.ClientException {
      throw const NetworkException();
    }
    switch (response.statusCode) {
      case 200:
        // Charset başlığına güvenme: OWM/Open-Meteo gövdesi UTF-8.
        return jsonDecode(utf8.decode(response.bodyBytes));
      case 401:
        throw const UnauthorizedException();
      case 404:
        throw CityNotFoundException(notFoundName ?? '');
      default:
        throw ServerException(response.statusCode);
    }
  }
}

/// Open-Meteo yanıtını modele çevirir. Ağdan bağımsız, testlerde fixture ile çağrılır.
///
/// Open-Meteo `timezone=auto` ile zamanları konumun yerel saatiyle verir; bunlar
/// uygulamanın "duvar saati" biçimine (UTC alanlarında yerel saat) çevrilir.
///
/// [seasonal] verilirse (mevsimsel API) kesin tahminin bittiği günden
/// [WeatherService.monthDays]. güne kadar eğilim günleri eklenir.
WeatherData parseOpenMeteo({
  required GeoPlace place,
  required Map<String, dynamic> json,
  Map<String, dynamic>? seasonal,
}) {
  final tz = Duration(seconds: (json['utc_offset_seconds'] as num).toInt());
  DateTime wall(String iso) => DateTime.parse('${iso}Z');

  final c = json['current'] as Map<String, dynamic>;
  final h = json['hourly'] as Map<String, dynamic>;
  final d = json['daily'] as Map<String, dynamic>;
  List<T> col<T>(Map<String, dynamic> m, String k) => (m[k] as List).cast<T>();

  final now = wall(c['time'] as String);
  final cond = WeatherCondition.fromWmo((c['weather_code'] as num).toInt());
  final isNight = (c['is_day'] as num?) == 0;
  final temp = (c['temperature_2m'] as num).round();
  final feels = (c['apparent_temperature'] as num).round();

  final hTimes = col<String>(h, 'time').map(wall).toList();
  final hTemp = col<num>(h, 'temperature_2m');
  final hFeels = col<num>(h, 'apparent_temperature');
  final hCode = col<num>(h, 'weather_code');
  final hPop = (h['precipitation_probability'] as List).cast<num?>();
  final hDay = col<num>(h, 'is_day');
  // Şu anki saat ve sonrası.
  final start = hTimes.lastIndexWhere((t) => !t.isAfter(now)).clamp(0, 1 << 30);
  HourlyForecast meteoHour(int i) => HourlyForecast(
    time: Fmt.hourMinute(hTimes[i]),
    temp: hTemp[i].round(),
    condition: WeatherCondition.fromWmo(hCode[i].toInt()),
    isNight: hDay[i] == 0,
    rainChance: (hPop[i] ?? 0).round(),
    feelsLike: hFeels[i].round(),
  );
  final rainNow = (hPop.elementAtOrNull(start) ?? 0).round();
  final hourly = <HourlyForecast>[
    HourlyForecast(
      time: 'Şimdi',
      temp: temp,
      condition: cond,
      isNight: isNight,
      rainChance: rainNow,
      feelsLike: feels,
    ),
    // Önümüzdeki 24 saat, saat başı.
    for (var i = start + 1; i < hTimes.length && i <= start + 24; i++)
      meteoHour(i),
  ];

  final dTimes = col<String>(d, 'time');
  final dMax = col<num>(d, 'temperature_2m_max');
  final dMin = col<num>(d, 'temperature_2m_min');
  final dCode = col<num>(d, 'weather_code');
  final daily = [
    for (var i = 0; i < dTimes.length && i < WeatherService.forecastDays; i++)
      DailyForecast(
        day: i == 0 ? 'Bugün' : Fmt.weekday(wall('${dTimes[i]}T12:00').weekday),
        date: Fmt.dayMonth(wall('${dTimes[i]}T12:00')),
        // Bugünün aralığı anlık sıcaklığı da kapsasın.
        high: i == 0 ? max(dMax[i].round(), temp) : dMax[i].round(),
        low: i == 0 ? min(dMin[i].round(), temp) : dMin[i].round(),
        condition: WeatherCondition.fromWmo(dCode[i].toInt()),
        hours: [
          for (final (j, t) in hTimes.indexed)
            // Saat başı; bugün geçmiş saatler atlanır.
            if (Fmt.isoDate(t) == dTimes[i] && (i > 0 || j >= start))
              meteoHour(j),
        ],
      ),
    ...seasonalTrend(seasonal, after: dTimes.isEmpty ? null : dTimes.last),
  ];

  // Gün doğumu/batımı yerel saat; model UTC an bekler.
  DateTime utc(String iso) => wall(iso).subtract(tz);
  final visibility = c['visibility'] as num?;

  return WeatherData(
    city: place.name,
    lat: (json['latitude'] as num?)?.toDouble() ?? place.lat,
    lon: (json['longitude'] as num?)?.toDouble() ?? place.lon,
    temp: temp,
    condition: cond,
    isNight: isNight,
    humidity: (c['relative_humidity_2m'] as num).round(),
    feelsLike: feels,
    windKmh: (c['wind_speed_10m'] as num).toDouble(),
    windDeg: (c['wind_direction_10m'] as num).round(),
    pressureHpa: (c['pressure_msl'] as num).round(),
    visibilityKm: visibility == null ? null : visibility / 1000,
    uvIndex: (c['uv_index'] as num?)?.round(),
    sunrise: utc(col<String>(d, 'sunrise').first),
    sunset: utc(col<String>(d, 'sunset').first),
    timezoneOffset: tz,
    rainProbability: rainNow,
    high: daily.first.high,
    low: daily.first.low,
    hourly: hourly,
    daily: daily,
    source: 'Open-Meteo',
  );
}

/// Mevsimsel topluluk tahmininden [after] gününden sonraki günler
/// ([WeatherService.monthDays]. güne kadar). Sıcaklıklar üyelerin ortalaması,
/// durum ana üyeden. Saatlik döküm yoktur; [DailyForecast.isTrend] işaretlidir.
List<DailyForecast> seasonalTrend(
  Map<String, dynamic>? json, {
  required String? after,
}) {
  final d = json?['daily'] as Map<String, dynamic>?;
  if (d == null || after == null) return const [];
  final times = (d['time'] as List).cast<String>();
  // `temperature_2m_max`, `temperature_2m_max_member01` …: hepsinin ortalaması.
  double? mean(String prefix, int i) {
    var sum = 0.0, n = 0;
    for (final e in d.entries) {
      if (!e.key.startsWith(prefix)) continue;
      final v = (e.value as List).elementAtOrNull(i) as num?;
      if (v == null) continue;
      sum += v;
      n++;
    }
    return n == 0 ? null : sum / n;
  }

  final codes = (d['weather_code'] as List?)?.cast<num?>() ?? const [];
  final start = times.indexWhere((t) => t.compareTo(after) > 0);
  if (start < 0) return const [];
  final days = <DailyForecast>[];
  for (var i = start; i < times.length; i++) {
    final hi = mean('temperature_2m_max', i),
        lo = mean('temperature_2m_min', i);
    if (hi == null || lo == null) continue;
    final date = DateTime.parse('${times[i]}T12:00Z');
    days.add(
      DailyForecast(
        day: Fmt.weekday(date.weekday),
        date: Fmt.dayMonth(date),
        high: hi.round(),
        low: lo.round(),
        condition: WeatherCondition.fromWmo(
          (codes.elementAtOrNull(i) ?? 3).toInt(),
        ),
        isTrend: true,
      ),
    );
  }
  return days
      .take(WeatherService.monthDays - WeatherService.forecastDays)
      .toList();
}

/// Bir noktanın anlık sıcaklığı ve durumu (ilçe listesi).
class CurrentBrief {
  const CurrentBrief({
    required this.temp,
    required this.condition,
    required this.isNight,
  });

  factory CurrentBrief.fromOpenMeteo(Map<String, dynamic> c) => CurrentBrief(
    temp: (c['temperature_2m'] as num).round(),
    condition: WeatherCondition.fromWmo((c['weather_code'] as num).toInt()),
    isNight: (c['is_day'] as num?) == 0,
  );

  final int temp;
  final WeatherCondition condition;
  final bool isNight;
}
