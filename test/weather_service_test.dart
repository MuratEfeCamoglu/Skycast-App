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

void main() {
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

    test('key yoksa ağa çıkmadan NoApiKeyException', () async {
      var called = false;
      final s = WeatherService(
        client: MockClient((_) async {
          called = true;
          return http.Response('', 200);
        }),
        apiKey: '',
      );
      expect(s.hasApiKey, isFalse);
      await expectLater(
        s.fetchWeather(_tokyo),
        throwsA(isA<NoApiKeyException>()),
      );
      expect(called, isFalse);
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
