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

  /// Konumun güncel durumu, saatlik ve günlük tahmini, UV indeksi.
  ///
  /// OWM anahtarı yoksa ya da reddedilirse veri Open-Meteo'dan gelir.
  Future<WeatherData> fetchWeather(GeoPlace place) async {
    if (!hasApiKey) return _fetchOpenMeteo(place);
    try {
      return await _fetchOwm(place);
    } on UnauthorizedException {
      return _fetchOpenMeteo(place);
    }
  }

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
    final json =
        await _get(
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
                'forecast_days': '5',
              }),
              notFoundName: place.name,
            )
            as Map<String, dynamic>;
    return parseOpenMeteo(place: place, json: json);
  }

  Future<WeatherData> _fetchOwm(GeoPlace place) async {
    Uri owm(String path) => Uri.https(_owmHost, '/data/2.5/$path', {
      'lat': '${place.lat}',
      'lon': '${place.lon}',
      'appid': _apiKey,
      'units': 'metric',
      'lang': 'tr',
    });
    final results = await Future.wait([
      _get(owm('weather'), notFoundName: place.name),
      _get(owm('forecast'), notFoundName: place.name),
      _fetchUv(place),
    ]);
    return parseWeather(
      place: place,
      current: results[0] as Map<String, dynamic>,
      forecast: results[1] as Map<String, dynamic>,
      uvIndex: results[2] as int?,
    );
  }

  /// UV, OWM'nin ücretsiz planında yok; anahtarsız Open-Meteo'dan alınır.
  /// Başarısız olursa hava durumunu engellemez, null döner.
  Future<int?> _fetchUv(GeoPlace place) async {
    try {
      final json =
          await _get(
                Uri.https(_meteoHost, '/v1/forecast', {
                  'latitude': '${place.lat}',
                  'longitude': '${place.lon}',
                  'current': 'uv_index',
                  'daily': 'uv_index_max',
                  'timezone': 'auto',
                  'forecast_days': '1',
                }),
              )
              as Map<String, dynamic>;
      final current =
          (json['current'] as Map<String, dynamic>?)?['uv_index'] as num?;
      final dailyMax =
          ((json['daily'] as Map<String, dynamic>?)?['uv_index_max'] as List?)
                  ?.first
              as num?;
      return (current ?? dailyMax)?.round();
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

  /// OWM `weather` + `forecast` yanıtlarını modele çevirir. Ağdan bağımsız, testlerde fixture ile çağrılır.
  ///
  /// Saatler ve gün sınırları şehrin saat dilimine göre hesaplanır (cihazınkine değil).
  static WeatherData parseWeather({
    required GeoPlace place,
    required Map<String, dynamic> current,
    required Map<String, dynamic> forecast,
    int? uvIndex,
  }) {
    final tz =
        (current['timezone'] as num?)?.toInt() ??
        ((forecast['city'] as Map<String, dynamic>?)?['timezone'] as num?)
            ?.toInt() ??
        0;
    // Şehrin duvar saati: UTC alanlarında yerel saat tutan DateTime.
    DateTime wall(int unix) =>
        DateTime.fromMillisecondsSinceEpoch((unix + tz) * 1000, isUtc: true);

    final main = current['main'] as Map<String, dynamic>;
    final wind = current['wind'] as Map<String, dynamic>? ?? const {};
    final weather = (current['weather'] as List).first as Map<String, dynamic>;
    final sys = current['sys'] as Map<String, dynamic>? ?? const {};
    final icon = weather['icon'] as String;
    final nowUnix = current['dt'] as int;
    final now = wall(nowUnix);
    final temp = (main['temp'] as num).toDouble();

    final slots = (forecast['list'] as List).cast<Map<String, dynamic>>();
    final upcoming = slots.where((s) => (s['dt'] as int) > nowUnix).toList();
    int pop(Map<String, dynamic> s) =>
        (((s['pop'] as num?) ?? 0) * 100).round();
    String slotIcon(Map<String, dynamic> s) =>
        ((s['weather'] as List).first as Map<String, dynamic>)['icon']
            as String;

    // "Şimdi" = anlık veri; ardından 3 saatlik dilimler (toplam ~24 saat).
    final rainNow = upcoming.isNotEmpty ? pop(upcoming.first) : 0;
    final hourly = <HourlyForecast>[
      HourlyForecast(
        time: 'Şimdi',
        temp: temp.round(),
        condition: WeatherCondition.fromOwmIcon(icon),
        isNight: icon.endsWith('n'),
        rainChance: rainNow,
        feelsLike: (main['feels_like'] as num).round(),
      ),
      for (final s in upcoming.take(7))
        HourlyForecast(
          time: Fmt.hourMinute(wall(s['dt'] as int)),
          temp: ((s['main'] as Map)['temp'] as num).round(),
          condition: WeatherCondition.fromOwmIcon(slotIcon(s)),
          isNight: slotIcon(s).endsWith('n'),
          rainChance: pop(s),
          feelsLike: ((s['main'] as Map)['feels_like'] as num).round(),
        ),
    ];

    // Günlük: bugün anlık değerle başlar (en yüksek/en düşük anlık sıcaklığı da kapsar);
    // diğer günlerin durumu öğlene en yakın dilimden alınır.
    final days = <String, _DayAcc>{};
    String key(DateTime d) => '${d.year}-${d.month}-${d.day}';
    days[key(now)] = _DayAcc(
      now,
      temp,
      temp,
      WeatherCondition.fromOwmIcon(icon),
      noonDistance: -1,
    );
    for (final s in slots) {
      final t = wall(s['dt'] as int);
      final m = s['main'] as Map<String, dynamic>;
      final hi = (m['temp_max'] as num).toDouble();
      final lo = (m['temp_min'] as num).toDouble();
      final cond = WeatherCondition.fromOwmIcon(slotIcon(s));
      final dist = (t.hour - 12).abs();
      final acc = days[key(t)];
      if (acc == null) {
        days[key(t)] = _DayAcc(t, hi, lo, cond, noonDistance: dist);
        continue;
      }
      if (hi > acc.high) acc.high = hi;
      if (lo < acc.low) acc.low = lo;
      if (acc.noonDistance >= 0 && dist < acc.noonDistance) {
        acc.condition = cond;
        acc.noonDistance = dist;
      }
    }
    final daily = [
      for (final (i, d) in days.values.take(5).indexed)
        DailyForecast(
          day: i == 0 ? 'Bugün' : Fmt.weekday(d.date.weekday),
          date: Fmt.dayMonth(d.date),
          high: d.high.round(),
          low: d.low.round(),
          condition: d.condition,
        ),
    ];

    final coord = current['coord'] as Map<String, dynamic>?;
    DateTime utc(int? unix) => DateTime.fromMillisecondsSinceEpoch(
      (unix ?? nowUnix) * 1000,
      isUtc: true,
    );

    return WeatherData(
      city: place.name,
      lat: (coord?['lat'] as num?)?.toDouble() ?? place.lat,
      lon: (coord?['lon'] as num?)?.toDouble() ?? place.lon,
      temp: temp.round(),
      condition: WeatherCondition.fromOwmIcon(icon),
      isNight: icon.endsWith('n'),
      humidity: (main['humidity'] as num).toInt(),
      feelsLike: (main['feels_like'] as num).round(),
      windKmh: ((wind['speed'] as num?) ?? 0).toDouble() * 3.6,
      windDeg: (wind['deg'] as num?)?.toInt() ?? 0,
      pressureHpa: (main['pressure'] as num).toInt(),
      visibilityKm: (current['visibility'] as num?) == null
          ? null
          : (current['visibility'] as num) / 1000,
      uvIndex: uvIndex,
      sunrise: utc(sys['sunrise'] as int?),
      sunset: utc(sys['sunset'] as int?),
      timezoneOffset: Duration(seconds: tz),
      rainProbability: rainNow,
      high: daily.first.high,
      low: daily.first.low,
      hourly: hourly,
      daily: daily,
    );
  }
}

/// Open-Meteo yanıtını modele çevirir. Ağdan bağımsız, testlerde fixture ile çağrılır.
///
/// Open-Meteo `timezone=auto` ile zamanları konumun yerel saatiyle verir; bunlar
/// uygulamanın "duvar saati" biçimine (UTC alanlarında yerel saat) çevrilir.
WeatherData parseOpenMeteo({
  required GeoPlace place,
  required Map<String, dynamic> json,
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
  // Şu anki saat dilimi ve sonrası; OWM'deki gibi 3 saat arayla 7 dilim.
  final start = hTimes.lastIndexWhere((t) => !t.isAfter(now)).clamp(0, 1 << 30);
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
    for (var i = start + 3; i < hTimes.length && i <= start + 21; i += 3)
      HourlyForecast(
        time: Fmt.hourMinute(hTimes[i]),
        temp: hTemp[i].round(),
        condition: WeatherCondition.fromWmo(hCode[i].toInt()),
        isNight: hDay[i] == 0,
        rainChance: (hPop[i] ?? 0).round(),
        feelsLike: hFeels[i].round(),
      ),
  ];

  final dTimes = col<String>(d, 'time');
  final dMax = col<num>(d, 'temperature_2m_max');
  final dMin = col<num>(d, 'temperature_2m_min');
  final dCode = col<num>(d, 'weather_code');
  final daily = [
    for (var i = 0; i < dTimes.length && i < 5; i++)
      DailyForecast(
        day: i == 0 ? 'Bugün' : Fmt.weekday(wall('${dTimes[i]}T12:00').weekday),
        date: Fmt.dayMonth(wall('${dTimes[i]}T12:00')),
        // Bugünün aralığı anlık sıcaklığı da kapsasın.
        high: i == 0 ? max(dMax[i].round(), temp) : dMax[i].round(),
        low: i == 0 ? min(dMin[i].round(), temp) : dMin[i].round(),
        condition: WeatherCondition.fromWmo(dCode[i].toInt()),
      ),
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

class _DayAcc {
  _DayAcc(
    this.date,
    this.high,
    this.low,
    this.condition, {
    required this.noonDistance,
  });

  final DateTime date;
  double high;
  double low;
  WeatherCondition condition;

  /// Seçili dilimin 12:00'ye uzaklığı (saat). -1: sabit (bugün, anlık durum).
  int noonDistance;
}
