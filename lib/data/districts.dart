import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/weather_models.dart';
import 'provinces.dart';

/// Bir ilçe: adı, iç noktası ve sınırları (geoBoundaries / OpenStreetMap, ODbL).
class District {
  const District(
    this.name,
    this.lat,
    this.lon,
    this.province, [
    this.rings = const [],
  ]);

  final String name;

  /// Sınırın içinde, kenarlara en uzak nokta: hava sorgusu ve harita simgesi burada.
  final double lat;
  final double lon;
  final Province province;

  /// Sınır halkaları, `Offset(boylam, enlem)` derece olarak.
  final List<List<Offset>> rings;

  /// [place] bu ilçe mi? (Ad aynı ve konum yakın; il merkezleriyle karışmasın.)
  bool matches(GeoPlace place) =>
      normalizeTr(place.name) == normalizeTr(name) &&
      (place.lat - lat).abs() < .3 &&
      (place.lon - lon).abs() < .3;

  /// Hava durumu sorgusu için konum. `state` ile il eşlemesi korunur.
  GeoPlace toPlace() => GeoPlace(
    name: name,
    lat: lat,
    lon: lon,
    country: 'TR',
    state: province.name,
  );
}

/// `assets/turkey_districts.json`:
/// `{"34": [["Kadıköy", 40.98, 29.06, [[lon*1000, lat*1000, …], …]], …], …}`.
abstract final class DistrictData {
  static const assetPath = 'assets/turkey_districts.json';

  static Future<Map<int, List<District>>>? _cache;

  /// İl plakasına göre ilçeler (ada göre sıralı). Bir kez yüklenip saklanır.
  static Future<Map<int, List<District>>> load([AssetBundle? bundle]) =>
      _cache ??= (bundle ?? rootBundle).loadString(assetPath).then(parse);

  static Map<int, List<District>> parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final byPlate = {for (final p in provinces) p.plate: p};
    return {
      for (final e in json.entries)
        if (byPlate[int.parse(e.key)] case final province?)
          province.plate: [
            for (final d in (e.value as List).cast<List<dynamic>>())
              District(
                d[0] as String,
                (d[1] as num).toDouble(),
                (d[2] as num).toDouble(),
                province,
                [
                  if (d.length > 3)
                    for (final ring in (d[3] as List).cast<List<dynamic>>())
                      [
                        for (var i = 0; i + 1 < ring.length; i += 2)
                          Offset(
                            (ring[i] as num) / 1000,
                            (ring[i + 1] as num) / 1000,
                          ),
                      ],
                ],
              ),
          ],
    };
  }
}
