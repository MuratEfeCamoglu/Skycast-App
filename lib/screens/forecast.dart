import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import '../widgets/city_app_bar.dart';
import '../widgets/day_forecast_tile.dart';

/// "Önümüzdeki günler nasıl?": aylık liste (16 gün kesin tahmin + uzun vadeli
/// eğilim), satıra dokununca o günün saat başı dökümü.
class ForecastScreen extends StatelessWidget {
  final WeatherData data;
  final bool isLoading;

  /// Aşağı çekince yeniden yükler.
  final Future<void> Function() onRefresh;

  const ForecastScreen({
    super.key,
    required this.data,
    required this.onRefresh,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final days = data.daily;
    final firstTrend = days.indexWhere((d) => d.isTrend);
    final rangeMin = days.isEmpty
        ? 0
        : days.map((d) => d.low).reduce((a, b) => a < b ? a : b);
    final rangeMax = days.isEmpty
        ? 0
        : days.map((d) => d.high).reduce((a, b) => a > b ? a : b);

    return Scaffold(
      appBar: CityAppBar(title: data.city, isLoading: isLoading),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          // Yüzen sekme çubuğu kadar boşluk (Scaffold.extendBody).
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            Text(
              days.length > 7 ? 'Aylık Tahmin' : '${days.length} Günlük Tahmin',
              style: AppText.sectionTitle,
            ),
            const SizedBox(height: 4),
            Text(
              'Saat başı ayrıntı için satıra dokunun',
              style: AppText.caption,
            ),
            const SizedBox(height: 14),
            if (days.isEmpty)
              Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: Text('Tahmin verisi yok', style: AppText.caption),
                ),
              ),
            for (final (i, day) in days.indexed) ...[
              if (i == firstTrend)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
                  child: Text(
                    'Uzun vadeli eğilim · ${days.length - i} gün\n'
                    'Mevsimsel modelden; kesinliği düşüktür.',
                    style: AppText.caption,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child:
                    DayForecastTile(
                          // Şehir değişince açık satırlar kapansın.
                          key: ValueKey('${data.city}-${day.date}'),
                          day: day,
                          rangeMin: rangeMin,
                          rangeMax: rangeMax,
                        )
                        .animate()
                        // Yalnız ilk satırlar sırayla gelsin; 30 satır beklemesin.
                        .fadeIn(duration: 250.ms, delay: (min(i, 8) * 50).ms)
                        .moveY(
                          begin: 10,
                          end: 0,
                          duration: 250.ms,
                          delay: (min(i, 8) * 50).ms,
                        ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
