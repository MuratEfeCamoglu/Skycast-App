import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:skycast/core/formatters.dart';
import 'package:skycast/core/weather_condition.dart';

void main() {
  group('WeatherCondition.fromOwmIcon', () {
    test('ikon kodlarını kategoriye çevirir', () {
      expect(WeatherCondition.fromOwmIcon('01d'), WeatherCondition.clear);
      expect(
        WeatherCondition.fromOwmIcon('03n'),
        WeatherCondition.partlyCloudy,
      );
      expect(WeatherCondition.fromOwmIcon('04d'), WeatherCondition.cloudy);
      expect(WeatherCondition.fromOwmIcon('09d'), WeatherCondition.rain);
      expect(WeatherCondition.fromOwmIcon('11d'), WeatherCondition.storm);
      expect(WeatherCondition.fromOwmIcon('13n'), WeatherCondition.snow);
      expect(WeatherCondition.fromOwmIcon('50d'), WeatherCondition.fog);
    });

    test('gece açık havada ay ikonu ve "Açık" etiketi', () {
      expect(WeatherCondition.clear.icon(isNight: true), LucideIcons.moon);
      expect(WeatherCondition.clear.label(isNight: true), 'Açık');
      expect(WeatherCondition.clear.label(), 'Güneşli');
    });
  });

  group('Fmt', () {
    test('rüzgar yönü', () {
      expect(Fmt.windDirection(0), 'Kuzey');
      expect(Fmt.windDirection(350), 'Kuzey');
      expect(Fmt.windDirection(90), 'Doğu');
      expect(Fmt.windDirection(225), 'Güneybatı');
      expect(Fmt.windDirection(315), 'Kuzeybatı');
    });

    test('UV etiketi', () {
      expect(Fmt.uvLabel(1), 'Düşük');
      expect(Fmt.uvLabel(6), 'Yüksek');
      expect(Fmt.uvLabel(11), 'Aşırı');
    });

    test('bugün etiketi', () {
      expect(Fmt.todayLabel(DateTime(2026, 12, 14)), 'BUGÜN • 14 ARA');
      expect(Fmt.todayLabel(DateTime(2026, 10, 3)), 'BUGÜN • 3 EKİ');
      expect(Fmt.todayLabel(DateTime(2026, 4, 3)), 'BUGÜN • 3 NİS');
    });
  });
}
