import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skycast/controllers/weather_controller.dart';
import 'package:skycast/services/location_store.dart';
import 'package:skycast/services/weather_service.dart';

/// Anahtarsız ve çevrimdışı servis: Open-Meteo yedeği de bağlantı hatası alır.
WeatherService _offline() => WeatherService(
  client: MockClient((_) async => throw http.ClientException('offline')),
  apiKey: '',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'ilk açılışta varsayılan konumlar; veri alınamazsa hata mesajı ve örnek veri',
    () async {
      final c = WeatherController(service: _offline());
      await c.init();
      expect(c.savedLocations.map((l) => l.city), [
        'Ankara',
        'İzmir',
        'Antalya',
      ]);
      expect(c.error, isNotNull);
      expect(c.data.daily.first.day, 'Bugün');
      expect(c.isLoading, isFalse);
    },
  );

  test('bulunamayan şehir listeye eklenmez', () async {
    final c = WeatherController(
      service: WeatherService(
        client: MockClient((_) async => http.Response('[]', 200)),
        apiKey: 'test-key',
      ),
    );
    await c.init();
    final before = c.savedLocations.length;
    final msg = await c.addCity('Olmayanşehir');
    expect(msg, contains('bulunamadı'));
    expect(c.savedLocations, hasLength(before));
  });

  test('sürükle-sırala kalıcıdır', () async {
    final c = WeatherController(service: _offline());
    await c.init();
    await c.reorder(0, 2); // Ankara en sona
    expect(c.savedLocations.map((l) => l.city), ['İzmir', 'Antalya', 'Ankara']);
    await c.reorder(2, 0); // geri başa
    final stored = await LocationStore().load();
    expect(stored!.map((l) => l.city), ['Ankara', 'İzmir', 'Antalya']);
  });

  test(
    'öneri: bulunamazsa boş liste, aynı konum ikinci kez eklenmez',
    () async {
      final c = WeatherController(
        service: WeatherService(
          client: MockClient((_) async => http.Response('[]', 200)),
          apiKey: 'test-key',
        ),
      );
      await c.init();
      expect(await c.suggest('Xyz'), isEmpty);
      final msg = await c.addPlace(c.savedLocations.first.place);
      expect(msg, contains('zaten'));
    },
  );

  test('silme kalıcıdır', () async {
    final c = WeatherController(service: _offline());
    await c.init();
    await c.remove(c.savedLocations.first);
    final stored = await LocationStore().load();
    expect(stored!.map((l) => l.city), ['İzmir', 'Antalya']);
  });
}
