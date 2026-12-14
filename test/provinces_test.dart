import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skycast/data/province_photo_credits.dart';
import 'package:skycast/data/provinces.dart';
import 'package:skycast/models/weather_models.dart';
import 'package:skycast/services/place_photo_service.dart';
import 'package:skycast/widgets/province_map.dart';

void main() {
  group('il listesi', () {
    test('81 il, plakalar 1–81 ve tekil', () {
      expect(provinces, hasLength(81));
      expect(provinces.map((p) => p.plate).toSet(), {
        for (var i = 1; i <= 81; i++) i,
      });
    });

    test('koordinatlar Türkiye sınırları içinde', () {
      for (final p in provinces) {
        expect(p.lat, inInclusiveRange(35.8, 42.2), reason: p.name);
        expect(p.lon, inInclusiveRange(25.6, 44.9), reason: p.name);
      }
    });

    test('her ilin fotoğrafı ve atıfı var', () {
      for (final p in provinces) {
        expect(File(p.assetPath).existsSync(), isTrue, reason: p.assetPath);
        expect(
          provincePhotoCredits[p.plate],
          startsWith('Foto: '),
          reason: p.name,
        );
      }
    });
  });

  group('isim eşleme', () {
    test('Türkçe karakter normalizasyonu', () {
      expect(normalizeTr('İSTANBUL'), 'istanbul');
      expect(normalizeTr('Istanbul'), 'istanbul');
      expect(normalizeTr('Şanlıurfa'), 'sanliurfa');
      expect(normalizeTr('Çanakkale'), 'canakkale');
      expect(normalizeTr('Hakkâri'), 'hakkari');
    });

    test('her il kendi adıyla, ASCII ve büyük harf yazımıyla bulunur', () {
      for (final p in provinces) {
        expect(provinceByName(p.name), same(p), reason: p.name);
        expect(
          provinceByName(p.name.toUpperCase()),
          same(p),
          reason: p.name.toUpperCase(),
        );
        expect(
          provinceByName(normalizeTr(p.name)),
          same(p),
          reason: normalizeTr(p.name),
        );
      }
    });

    test('eski adlar ve ekler', () {
      expect(provinceByName('Afyon')?.plate, 3);
      expect(provinceByName('Antep')?.plate, 27);
      expect(provinceByName('İçel')?.plate, 33);
      expect(provinceByName('Maraş')?.plate, 46);
      expect(provinceByName('Urfa')?.plate, 63);
      expect(provinceByName('Rize ili')?.plate, 53);
      expect(provinceByName('Sanliurfa Province')?.plate, 63);
      expect(provinceByName('Igdir')?.plate, 76);
      expect(provinceByName('Paris'), isNull);
    });

    test('ilçe aramasında geocoding state alanından il', () {
      const kadikoy = GeoPlace(
        name: 'Kadıköy',
        lat: 40.99,
        lon: 29.03,
        country: 'TR',
        state: 'İstanbul',
      );
      expect(provinceFor(kadikoy)?.plate, 34);
    });

    test('state yoksa Türkiye içinde en yakın il merkezi', () {
      const urgup = GeoPlace(
        name: 'Ürgüp',
        lat: 38.63,
        lon: 34.91,
        country: 'TR',
      );
      expect(provinceFor(urgup)?.name, 'Nevşehir');
    });

    test('yurt dışı konumlar il sayılmaz', () {
      const paris = GeoPlace(
        name: 'Paris',
        lat: 48.85,
        lon: 2.35,
        country: 'FR',
      );
      const batumi = GeoPlace(
        name: 'Batumi',
        lat: 41.64,
        lon: 41.63,
        country: 'GE',
      );
      expect(provinceFor(paris), isNull);
      expect(provinceFor(batumi), isNull);
    });

    test('ülke bilgisi olmayan kayıtlı konum adıyla eşleşir', () {
      expect(provinceFor(istanbul)?.plate, 34);
      expect(defaultSavedPlaces.map((p) => provinceFor(p)?.plate), [6, 35, 7]);
    });
  });

  test('harita verisi 81 ili içerir', () {
    final data = TurkeyMapData.parse(
      File('assets/turkey_provinces.json').readAsStringSync(),
    );
    expect(data.shapes.keys.toSet(), {for (final p in provinces) p.plate});

    // İl merkezi hangi şeklin içine düşüyorsa o, ilin kendisi olmalı (plaka eşlemesi doğru).
    // Kıyıdaki merkezler sadeleştirilmiş sınırın dışında kalabilir; onlar sayılmaz.
    final json =
        jsonDecode(File('assets/turkey_provinces.json').readAsStringSync())
            as Map;
    final proj = json['proj'] as Map;
    var inside = 0;
    for (final p in provinces) {
      final point = Offset(
        (p.lon * (proj['k'] as num) - (proj['x0'] as num)) * (proj['s'] as num),
        (-p.lat - (proj['y0'] as num)) * (proj['s'] as num),
      );
      final hits = [
        for (final e in data.shapes.entries)
          if (e.value.contains(point)) e.key,
      ];
      if (hits.isEmpty) continue;
      inside++;
      expect(hits, [p.plate], reason: p.name);
    }
    expect(inside, greaterThan(65));
  });

  group('fotoğraf kaynağı', () {
    test('il → gömülü fotoğraf ve atıf', () {
      const rize = GeoPlace(name: 'Rize', lat: 41.02, lon: 40.52);
      final photo = PlacePhotoService().localPhoto(rize)!;
      expect((photo.image as AssetImage).assetName, 'assets/provinces/53.webp');
      expect(photo.credit, contains('CC BY'));
    });

    test('yurt dışı → Vikipedi; harita dönen dil atlanır', () async {
      final service = PlacePhotoService(
        client: MockClient((r) async {
          final img = r.url.host.startsWith('tr')
              ? 'https://upload.wikimedia.org/x/Paris_location_map.svg.png'
              : 'https://upload.wikimedia.org/x/Paris_skyline.jpg';
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'type': 'standard',
                'thumbnail': {'source': img},
              }),
            ),
            200,
          );
        }),
      );
      const paris = GeoPlace(
        name: 'Paris',
        lat: 48.85,
        lon: 2.35,
        country: 'FR',
      );
      expect(service.localPhoto(paris), isNull);
      final photo = await service.onlinePhoto(paris);
      expect(
        (photo!.image as CachedNetworkImageProvider).url,
        endsWith('Paris_skyline.jpg'),
      );
      expect(photo.credit, contains('(en)'));
    });

    test('ağ yoksa null (gradyan kalır)', () async {
      final service = PlacePhotoService(
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      const oslo = GeoPlace(name: 'Oslo', lat: 59.9, lon: 10.7, country: 'NO');
      expect(await service.onlinePhoto(oslo), isNull);
    });
  });
}
