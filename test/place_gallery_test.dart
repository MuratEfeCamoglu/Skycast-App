import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skycast/core/weather_condition.dart';
import 'package:skycast/data/districts.dart';
import 'package:skycast/models/weather_models.dart';
import 'package:skycast/services/place_photo_service.dart';
import 'package:skycast/widgets/place_backdrop.dart';

/// 1x1 saydam PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _FakePhotos extends PlacePhotoService {
  _FakePhotos(this.photos);

  final List<PlacePhoto> photos;

  @override
  Future<List<PlacePhoto>> gallery(GeoPlace place) async => photos;
}

const _soke = GeoPlace(
  name: 'Söke',
  lat: 37.75,
  lon: 27.4,
  country: 'TR',
  state: 'Aydın',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final index =
      jsonDecode(File(PlacePhotoService.indexPath).readAsStringSync())
          as Map<String, dynamic>;

  test('fotoğraf dizini geçerli: gerçek ilçeler, atıflı ve tekrarsız', () {
    final districts = DistrictData.parse(
      File(DistrictData.assetPath).readAsStringSync(),
    );
    index.forEach((plate, entries) {
      final real = districts[int.parse(plate)]!.map((d) => d.name).toSet();
      (entries as Map<String, dynamic>).forEach((name, photos) {
        expect(real, contains(name), reason: plate);
        final files = [for (final p in photos as List) (p as List)[0]];
        expect(files, isNotEmpty, reason: name);
        expect(files.toSet().length, files.length, reason: name);
        for (final p in photos) {
          expect((p as List)[1], contains(' · '), reason: '$name ${p[0]}');
        }
      });
    });
  });

  test('ilçe galerisi dizinden gelir, simge yer başta', () async {
    final photos = await PlacePhotoService().gallery(_soke);
    expect(photos.length, greaterThan(1));
    expect(photos.first.caption, 'Priene Antik Kenti');
    expect(
      (photos.first.image as CachedNetworkImageProvider).url,
      startsWith('https://commons.wikimedia.org/wiki/Special:FilePath/'),
    );
  });

  group('PlaceBackdrop galerisi', () {
    late PlacePhotoService original;
    setUp(() => original = PlacePhotoService.instance);
    tearDown(() => PlacePhotoService.instance = original);

    PlacePhoto photo(String name, {bool broken = false}) => PlacePhoto(
      MemoryImage(
        // Her fotoğraf ayrı bayt dizisi: önbellekte karışmasın.
        broken ? utf8.encode('bozuk') : base64Decode(base64Encode(_png)),
      ),
      'Kişi · CC0',
      caption: name,
    );

    Future<void> show(
      WidgetTester tester,
      List<PlacePhoto> photos, {
      bool reduceMotion = false,
    }) async {
      PlacePhotoService.instance = _FakePhotos(photos);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduceMotion),
            child: const Center(
              child: SizedBox(
                width: 360,
                height: 300,
                child: PlaceBackdrop(
                  place: _soke,
                  condition: WeatherCondition.clear,
                  isNight: false,
                  gallery: true,
                  kenBurns: false,
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    // Görsel çözme gerçek zaman ister.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('kendiliğinden değişir, açılmayanı atlar', (tester) async {
      await show(tester, [photo('A'), photo('X', broken: true), photo('C')]);
      expect(find.text('A'), findsOneWidget);

      await tester.pump(const Duration(seconds: 8));
      await settle(tester);
      expect(find.text('X'), findsNothing);
      expect(find.text('A'), findsOneWidget);

      await tester.pump(const Duration(seconds: 8));
      await settle(tester);
      expect(find.text('C'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('hareketi azalt: beklemez ama kaydırınca geçer', (
      tester,
    ) async {
      await show(tester, [photo('A'), photo('B')], reduceMotion: true);
      await tester.pump(const Duration(seconds: 30));
      await settle(tester);
      expect(find.text('A'), findsOneWidget);

      await tester.fling(
        find.byType(PlaceBackdrop),
        const Offset(-200, 0),
        1000,
      );
      await settle(tester);
      expect(find.text('B'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
