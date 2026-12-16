import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skycast/core/weather_condition.dart';
import 'package:skycast/core/weather_exception.dart';
import 'package:skycast/models/weather_models.dart';
import 'package:skycast/services/weather_service.dart';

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

    test('saatlik: Şimdi + saat başı yerel saatler', () {
      expect(w.hourly.first.time, 'Şimdi');
      expect(w.hourly.skip(1).map((h) => h.time).take(3), [
        '11:00',
        '12:00',
        '13:00',
      ]);
      expect(w.hourly[2].condition, WeatherCondition.rain);
      // Fixture 23:00'te bitiyor: 11:00…23:00 = 13 saat.
      expect(w.hourly, hasLength(14));
      expect(w.hourly.last.isNight, isTrue);
    });

    test('gün doğumu UTC ana çevrilir', () {
      expect(w.sunrise, DateTime.utc(2026, 12, 13, 21, 43));
      expect(w.daily.first.day, 'Bugün');
      expect(w.daily.length, 3);
    });

    test('gün dökümü: o günün saat başı tahminleri', () {
      // Anlık 10:15: bugün 10:00'dan önceki saatler atlanır.
      expect(w.daily.first.hours.first.time, '10:00');
      expect(w.daily.first.hours, hasLength(14));
      expect(w.daily.first.hours[2].rainChance, 70);
      expect(w.daily[1].hours, isEmpty); // fixture'da saatlik veri yok
    });

    test('WMO kodları', () {
      expect(WeatherCondition.fromWmo(0), WeatherCondition.clear);
      expect(WeatherCondition.fromWmo(45), WeatherCondition.fog);
      expect(WeatherCondition.fromWmo(81), WeatherCondition.rain);
      expect(WeatherCondition.fromWmo(86), WeatherCondition.snow);
      expect(WeatherCondition.fromWmo(95), WeatherCondition.storm);
    });
  });

  group('aylık tahmin (mevsimsel eğilim)', () {
    final seasonal = <String, dynamic>{
      'daily': {
        'time': ['2026-12-15', '2026-12-16', '2026-12-17', '2026-12-18'],
        'temperature_2m_max': [9.0, 10.0, 12.0, 14.0],
        'temperature_2m_max_member01': [11.0, 12.0, 14.0, 16.0],
        'temperature_2m_min': [1.0, 2.0, 3.0, 4.0],
        'temperature_2m_min_member01': [3.0, 4.0, 5.0, 6.0],
        'weather_code': [3, 61, 71, 0],
      },
    };

    test('kesin tahminden sonraki günler eklenir, üyeler ortalanır', () {
      final w = parseOpenMeteo(
        place: _tokyo,
        json: _openMeteo,
        seasonal: seasonal,
      );
      // Kesin tahmin 16 Ara'da bitiyor: 17 ve 18 Ara eğilim günü.
      expect(w.daily, hasLength(5));
      final trend = w.daily.where((d) => d.isTrend).toList();
      expect(trend.map((d) => d.date), ['17 Ara', '18 Ara']);
      expect(trend.first.high, 13);
      expect(trend.first.low, 4);
      expect(trend.first.condition, WeatherCondition.snow);
      expect(trend.first.hours, isEmpty);
      expect(w.daily.take(3).any((d) => d.isTrend), isFalse);
    });

    test('mevsimsel veri yoksa yalnız kesin tahmin', () {
      expect(seasonalTrend(null, after: '2026-12-16'), isEmpty);
    });
  });

  test('çiğ noktası Magnus formülüyle', () {
    expect(dewPointC(20, 50), closeTo(9.3, 0.2));
    expect(dewPointC(30, 70), closeTo(23.9, 0.2));
  });

  group('HTTP hataları', () {
    WeatherService service(http.Response Function(http.Request) handler) =>
        WeatherService(
          client: MockClient((r) async => handler(r)),
          apiKey: 'test-key',
        );

    test('tahmin anahtar olsa da Open-Meteo\'dan gelir', () async {
      final hosts = <String>{};
      final s = WeatherService(
        client: MockClient((r) async {
          hosts.add(r.url.host);
          return r.url.host == 'api.open-meteo.com'
              ? http.Response(jsonEncode(_openMeteo), 200)
              : http.Response('fail', 500);
        }),
        apiKey: 'test-key',
      );
      final w = await s.fetchWeather(_tokyo);
      expect(hosts, {'api.open-meteo.com', 'seasonal-api.open-meteo.com'});
      expect(w.source, 'Open-Meteo');
      // Mevsimsel servis düşerse liste kesin tahminle kalır.
      expect(w.daily.any((d) => d.isTrend), isFalse);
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
  });
}
