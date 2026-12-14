import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skycast/core/weather_condition.dart';
import 'package:skycast/core/weather_exception.dart';
import 'package:skycast/models/weather_models.dart';
import 'package:skycast/services/weather_service.dart';

Map<String, dynamic> _fixture(String name) =>
    jsonDecode(File('test/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;

const _tokyo = GeoPlace(name: 'Tokyo', lat: 35.69, lon: 139.69, country: 'JP');

/// Open-Meteo yanıtı (timezone=auto, Tokyo UTC+9), saatlik 24 saat.
final _openMeteo = <String, dynamic>{
  'latitude': 35.7,
  'longitude': 139.7,
  'utc_offset_seconds': 32400,
  'current': {
    'time': '2026-12-14T10:15',
    'temperature_2m': 8.6,
    'relative_humidity_2m': 55,
    'apparent_temperature': 6.2,
    'is_day': 1,
    'weather_code': 2,
    'pressure_msl': 1018.4,
    'wind_speed_10m': 12.3,
    'wind_direction_10m': 300,
    'uv_index': 2.4,
    'visibility': 24000.0,
  },
  'hourly': {
    'time': [
      for (var h = 0; h < 24; h++) '2026-12-14T${'$h'.padLeft(2, '0')}:00',
    ],
    'temperature_2m': [for (var h = 0; h < 24; h++) 5 + h * 0.5],
    'apparent_temperature': [for (var h = 0; h < 24; h++) 3 + h * 0.5],
    'weather_code': [for (var h = 0; h < 24; h++) h < 12 ? 2 : 61],
    'precipitation_probability': [
      for (var h = 0; h < 24; h++) h < 12 ? 10 : 70,
    ],
    'is_day': [for (var h = 0; h < 24; h++) h >= 7 && h < 17 ? 1 : 0],
  },
  'daily': {
    'time': ['2026-12-14', '2026-12-15', '2026-12-16'],
    'weather_code': [2, 61, 0],
    'temperature_2m_max': [11.2, 9.0, 12.0],
    'temperature_2m_min': [3.1, 4.0, 2.0],
    'sunrise': ['2026-12-14T06:43', '2026-12-15T06:44', '2026-12-16T06:44'],
    'sunset': ['2026-12-14T16:29', '2026-12-15T16:30', '2026-12-16T16:30'],
  },
};

void main() {
  group('parseOpenMeteo (Tokyo, UTC+9)', () {
    late WeatherData w;
    setUp(() => w = parseOpenMeteo(place: _tokyo, json: _openMeteo));

    test('anlık değerler ve kaynak', () {
      expect(w.temp, 9);
      expect(w.condition, WeatherCondition.partlyCloudy);
      expect(w.isNight, isFalse);
      expect(w.visibilityKm, 24);
      expect(w.uvIndex, 2);
      expect(w.source, 'Open-Meteo');
    });

    test('saatlik: Şimdi + 3 saat arayla yerel saatler', () {
      expect(w.hourly.first.time, 'Şimdi');
      expect(w.hourly.skip(1).map((h) => h.time).take(3), [
        '13:00',
        '16:00',
        '19:00',
      ]);
      expect(w.hourly[1].condition, WeatherCondition.rain);
      expect(w.hourly[3].isNight, isTrue);
    });

    test('gün doğumu UTC ana çevrilir', () {
      expect(w.sunrise, DateTime.utc(2026, 12, 13, 21, 43));
      expect(w.daily.first.day, 'Bugün');
      expect(w.daily.length, 3);
    });

    test('WMO kodları', () {
      expect(WeatherCondition.fromWmo(0), WeatherCondition.clear);
      expect(WeatherCondition.fromWmo(45), WeatherCondition.fog);
      expect(WeatherCondition.fromWmo(81), WeatherCondition.rain);
      expect(WeatherCondition.fromWmo(86), WeatherCondition.snow);
      expect(WeatherCondition.fromWmo(95), WeatherCondition.storm);
    });
  });

  group('parseWeather (Tokyo fixture, UTC+9)', () {
    late WeatherData w;
    setUp(() {
      w = WeatherService.parseWeather(
        place: _tokyo,
        current: _fixture('owm_current_tokyo'),
        forecast: _fixture('owm_forecast_tokyo'),
        uvIndex: 3,
      );
    });

    test('saatler cihazın değil şehrin saat dilimiyle', () {
      expect(w.timezoneOffset, const Duration(hours: 9));
      // Anlık veri 12:00 JST; ilk tahmin dilimi 15:00 JST.
      expect(w.hourly.map((h) => h.time).take(3), ['Şimdi', '15:00', '18:00']);
      expect(w.hourly, hasLength(8));
    });

    test('"Şimdi" anlık veriden gelir, yağış ihtimali ilk dilimden', () {
      expect(w.hourly.first.temp, 15); // 14.6
      expect(w.hourly.first.condition, WeatherCondition.clear);
      expect(w.rainProbability, 35);
    });

    test('günler şehrin takvimine göre gruplanır', () {
      expect(w.daily.first.day, 'Bugün');
      expect(w.daily.first.date, '14 Ara');
      expect(w.daily[1].day, 'Sal');
      expect(w.daily[1].date, '15 Ara');
      expect(w.daily, hasLength(5));
    });

    test('günlük durum öğlene en yakın dilimden alınır', () {
      // 15 Ara: gece dilimleri yağmurlu, 12:00 açık.
      expect(w.daily[1].condition, WeatherCondition.clear);
    });

    test('bugünün en yükseği anlık sıcaklığı da kapsar', () {
      // Kalan dilimlerin en yükseği 12.5; anlık 14.6.
      expect(w.daily.first.high, 15);
      expect(w.high, 15);
      expect(w.low, 8);
    });

    test('birimler sayısal ve doğru', () {
      expect(w.windKmh, closeTo(18.0, 0.01)); // 5 m/s
      expect(w.windDirection, 'Doğu');
      expect(w.pressureHpa, 1018);
      expect(w.visibilityKm, 10);
      expect(w.uvIndex, 3);
      expect(
        w.sunset.difference(w.sunrise),
        const Duration(hours: 9, minutes: 30),
      );
    });

    test('çiğ noktası Magnus formülüyle', () {
      expect(dewPointC(20, 50), closeTo(9.3, 0.2));
      expect(dewPointC(30, 70), closeTo(23.9, 0.2));
      expect(w.dewPoint, closeTo(dewPointC(15, 50), 0.001));
    });
  });

  group('HTTP hataları', () {
    WeatherService service(http.Response Function(http.Request) handler) =>
        WeatherService(
          client: MockClient((r) async => handler(r)),
          apiKey: 'test-key',
        );

    test('key yoksa Open-Meteo kullanılır', () async {
      final hosts = <String>[];
      final s = WeatherService(
        client: MockClient((r) async {
          hosts.add(r.url.host);
          return http.Response(jsonEncode(_openMeteo), 200);
        }),
        apiKey: '',
      );
      expect(s.hasApiKey, isFalse);
      final w = await s.fetchWeather(_tokyo);
      expect(hosts, ['api.open-meteo.com']);
      expect(w.source, 'Open-Meteo');
    });

    test('OWM 401 verirse Open-Meteo yedeğine geçer', () async {
      final s = WeatherService(
        client: MockClient(
          (r) async => r.url.host == 'api.open-meteo.com'
              ? http.Response(jsonEncode(_openMeteo), 200)
              : http.Response('{"cod":401}', 401),
        ),
        apiKey: 'test-key',
      );
      expect((await s.fetchWeather(_tokyo)).source, 'Open-Meteo');
    });

    test('ilçeler tek istekte, sırayla', () async {
      final s = WeatherService(
        client: MockClient(
          (r) async => http.Response(
            jsonEncode([
              for (final t in [10.4, -2.6])
                {
                  'current': {
                    'temperature_2m': t,
                    'weather_code': 71,
                    'is_day': 1,
                  },
                },
            ]),
            200,
          ),
        ),
        apiKey: '',
      );
      final briefs = await s.fetchCurrentMany([_tokyo, _tokyo]);
      expect(briefs.map((b) => b.temp), [10, -3]);
      expect(briefs.first.condition, WeatherCondition.snow);
    });

    test('örnek dosyadaki yer tutucu key sayılmaz', () {
      expect(
        WeatherService(apiKey: 'BURAYA_OPENWEATHERMAP_API_KEY').hasApiKey,
        isFalse,
      );
    });

    test('401 → UnauthorizedException', () async {
      final s = service((_) => http.Response('{"cod":401}', 401));
      await expectLater(
        s.fetchWeather(_tokyo),
        throwsA(isA<UnauthorizedException>()),
      );
    });

    test('bağlantı hatası → NetworkException', () async {
      final s = WeatherService(
        client: MockClient((_) async => throw http.ClientException('offline')),
        apiKey: 'test-key',
      );
      await expectLater(
        s.searchPlaces('Rize'),
        throwsA(isA<NetworkException>()),
      );
    });

    test('geocoding boş dönerse CityNotFoundException', () async {
      final s = service((_) => http.Response('[]', 200));
      await expectLater(
        s.searchPlaces('Xyzabc'),
        throwsA(isA<CityNotFoundException>()),
      );
    });

    test('geocoding Türkçe adı tercih eder', () async {
      final s = service(
        (_) => http.Response(
          jsonEncode([
            {
              'name': 'Istanbul',
              'local_names': {'tr': 'İstanbul'},
              'lat': 41.0,
              'lon': 28.9,
              'country': 'TR',
              'state': 'İstanbul',
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      final places = await s.searchPlaces('istanbul');
      expect(places.single.name, 'İstanbul');
      expect(places.single.state, 'İstanbul');
    });

    test('UV servisi düşerse hava durumu yine gelir, UV null', () async {
      final s = service((r) {
        if (r.url.host == 'api.open-meteo.com') {
          return http.Response('fail', 500);
        }
        final name = r.url.path.endsWith('forecast')
            ? 'owm_forecast_tokyo'
            : 'owm_current_tokyo';
        return http.Response.bytes(
          utf8.encode(jsonEncode(_fixture(name))),
          200,
        );
      });
      final w = await s.fetchWeather(_tokyo);
      expect(w.uvIndex, isNull);
      expect(w.city, 'Tokyo');
    });
  });
}
