import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:skycast/data/district_highlights.dart';
import 'package:skycast/data/districts.dart';
import 'package:skycast/data/provinces.dart';
import 'package:skycast/models/weather_models.dart';
import 'package:skycast/services/place_photo_service.dart';

void main() {
  final data = DistrictData.parse(
    File(DistrictData.assetPath).readAsStringSync(),
  );

  test('öne çıkan ve simgeli ilçeler gerçekten o ilin ilçesi', () {
    for (final MapEntry(key: plate, value: names) in [
      ...majorDistricts.entries,
      for (final e in districtLandmarks.entries)
        MapEntry(e.key, e.value.keys.toSet()),
    ]) {
      final real = data[plate]!.map((d) => d.name).toSet();
      for (final n in names) {
        expect(real, contains(n), reason: '$plate $n');
      }
    }
  });

  GeoPlace district(String name, String province) {
    final p = provinces.firstWhere((p) => p.name == province);
    return GeoPlace(
      name: name,
      lat: p.lat,
      lon: p.lon,
      country: 'TR',
      state: province,
    );
  }

  test('simge: seçilmiş, yoksa ilçe maddesi; il merkezinde yok', () {
    expect(
      landmarkFor(district('Kuşadası', 'Aydın'))!.article,
      'Güvercinada Kalesi',
    );
    expect(landmarkFor(district('Fatih', 'İstanbul'))!.title, 'Ayasofya');
    final auto = landmarkFor(district('Tonya', 'Trabzon'))!;
    expect(auto.title, 'Tonya');
    expect(auto.article, 'Tonya, Trabzon');
    expect(landmarkFor(district('Trabzon', 'Trabzon')), isNull);
  });

  test('madde görseli harita ise Wikidata görseline geçilir', () async {
    final hosts = <String>[];
    final service = PlacePhotoService(
      client: MockClient((r) async {
        hosts.add(r.url.host);
        final body = r.url.host == 'www.wikidata.org'
            ? {
                'entities': {
                  'Q1': {
                    'claims': {
                      'P18': [
                        {
                          'mainsnak': {
                            'datavalue': {'value': 'Tonya merkez.jpg'},
                          },
                        },
                      ],
                    },
                  },
                },
              }
            : {
                'query': {
                  'pages': {
                    '1': {
                      'title': 'Tonya',
                      'thumbnail': {
                        'source':
                            'https://upload.wikimedia.org/x/Trabzon_location_Tonya.png?utm_source=x',
                      },
                      'pageprops': {'wikibase_item': 'Q1'},
                    },
                  },
                },
              };
        return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
      }),
    );
    final photo = await service.landmarkPhoto(district('Tonya', 'Trabzon'));
    expect(hosts, ['tr.wikipedia.org', 'www.wikidata.org']);
    expect(
      (photo!.image as CachedNetworkImageProvider).url,
      'https://commons.wikimedia.org/wiki/Special:FilePath/Tonya%20merkez.jpg?width=1280',
    );
    expect(photo.caption, 'Tonya');
  });

  test('Marmaris gibi adlar arma sanılmaz', () async {
    final service = PlacePhotoService(
      client: MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'query': {
                'pages': {
                  '1': {
                    'title': 'Marmaris Kalesi',
                    'thumbnail': {
                      'source':
                          'https://upload.wikimedia.org/x/Marmaris_castle.jpg',
                    },
                  },
                },
              },
            }),
          ),
          200,
        ),
      ),
    );
    final photo = await service.landmarkPhoto(district('Marmaris', 'Muğla'));
    expect(photo?.caption, 'Marmaris Kalesi');
  });
}
