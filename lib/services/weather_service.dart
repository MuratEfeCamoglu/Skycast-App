import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
  static const Duration _timeout = Duration(seconds: 10);

  final http.Client _client;
  final String _apiKey;

  /// Geçerli bir key var mı? Örnek dosyadaki yer tutucu da "yok" sayılır.
  bool get hasApiKey => _apiKey.isNotEmpty && !_apiKey.startsWith('BURAYA');

  /// İsimden konum adayları (OWM Geocoding). Bulunamazsa [CityNotFoundException].
  Future<List<GeoPlace>> searchPlaces(String query) async {
    if (!hasApiKey) throw const NoApiKeyException();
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

  /// Konumun güncel durumu, 3 saatlik tahmini ve UV indeksi.
  Future<WeatherData> fetchWeather(GeoPlace place) async {
    if (!hasApiKey) throw const NoApiKeyException();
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
                Uri.https('api.open-meteo.com', '/v1/forecast', {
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
