import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:skycast/data/districts.dart';
import 'package:skycast/data/provinces.dart';

void main() {
  final data = DistrictData.parse(
    File(DistrictData.assetPath).readAsStringSync(),
  );

  test('81 ilin hepsinde ilçe var', () {
    expect(data.length, 81);
    expect(data.values.every((v) => v.isNotEmpty), isTrue);
  });

  test('ilçeler kendi ilinin sınırına yakın', () {
    for (final list in data.values) {
      for (final d in list) {
        expect((d.lat - d.province.lat).abs(), lessThan(2.5), reason: d.name);
        expect((d.lon - d.province.lon).abs(), lessThan(3), reason: d.name);
      }
    }
  });

  test('Türkçe adlar', () {
    final ist = data[34]!.map((d) => d.name);
    expect(ist, containsAll(['Kadıköy', 'Üsküdar', 'Şişli', 'Beşiktaş']));
    expect(data[81]!.map((d) => d.name), contains('Düzce'));
  });

  test('resmi ilçe sayısı ve Aydın örneği', () {
    expect(data.values.fold<int>(0, (n, v) => n + v.length), 973);
    final aydin = data[9]!.map((d) => d.name).toList();
    expect(aydin, hasLength(17));
    expect(aydin, containsAll(['Efeler', 'Kuşadası', 'Didim', 'Söke']));
  });

  test('her ilçenin sınırı var ve simge noktası sınırın içinde', () {
    for (final list in data.values) {
      for (final d in list) {
        expect(d.rings, isNotEmpty, reason: d.name);
        final path = Path()..fillType = PathFillType.evenOdd;
        for (final r in d.rings) {
          path.addPolygon(r, true);
        }
        expect(path.contains(Offset(d.lon, d.lat)), isTrue, reason: d.name);
      }
    }
  });

  test('Türk alfabesi sıralaması', () {
    final names = ['Şile', 'Sarıyer', 'Çatalca', 'Cide', 'İzmir', 'Iğdır'];
    names.sort(trCompare);
    expect(names, ['Cide', 'Çatalca', 'Iğdır', 'İzmir', 'Sarıyer', 'Şile']);
  });

  test('toPlace il eşlemesini korur', () {
    final kadikoy = data[34]!.firstWhere((d) => d.name == 'Kadıköy');
    expect(provinceFor(kadikoy.toPlace())?.plate, 34);
  });
}
