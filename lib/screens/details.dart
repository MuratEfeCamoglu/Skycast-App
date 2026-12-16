import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/formatters.dart';
import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import '../widgets/city_app_bar.dart';
import '../widgets/gauges.dart';
import '../widgets/metric_card.dart';

/// "Rakamların ayrıntısı": hero yok, her metrik görselleştirilmiş.
class DetailsScreen extends StatelessWidget {
  final WeatherData data;
  final bool isLoading;

  /// Aşağı çekince yeniden yükler.
  final Future<void> Function() onRefresh;

  const DetailsScreen({
    super.key,
    required this.data,
    required this.onRefresh,
    this.isLoading = false,
  });

  /// iOS sistem renkleriyle UV seviyesi (WHO ölçeği).
  static Color _uvColor(int uv) => uv <= 2
      ? const Color(0xFF34C759)
      : uv <= 5
      ? const Color(0xFFFFCC00)
      : uv <= 7
      ? const Color(0xFFFF9500)
      : uv <= 10
      ? const Color(0xFFFF3B30)
      : const Color(0xFFAF52DE);

  @override
  Widget build(BuildContext context) {
    final uv = data.uvIndex;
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
            MetricGrid(
              children: [
                MetricCard(
                  label: 'UV İndeksi',
                  value: uv == null ? '—' : '$uv · ${Fmt.uvLabel(uv)}',
                  subtext: Fmt.uvNote(uv),
                  icon: LucideIcons.sun,
                  graphic: ArcGauge(
                    fraction: (uv ?? 0) / 11,
                    color: uv == null ? AppColors.border : _uvColor(uv),
                    value: uv?.toString() ?? '—',
                    unit: uv == null ? '' : Fmt.uvLabel(uv),
                  ),
                ),
                MetricCard(
                  label: 'Nem',
                  value: '%${data.humidity}',
                  subtext: Fmt.dewPointNote(data.dewPoint),
                  icon: LucideIcons.droplets,
                  graphic: ArcGauge(
                    fraction: data.humidity / 100,
                    color: AppColors.primary,
                    value: '%${data.humidity}',
                  ),
                ),
                MetricCard(
                  label: 'Rüzgar',
                  value: Fmt.windSpeed(data.windKmh),
                  subtext: Fmt.windNote(data.windKmh, data.windDirection),
                  icon: LucideIcons.wind,
                  graphic: WindCompass(deg: data.windDeg, kmh: data.windKmh),
                ),
                MetricCard(
                  label: 'Basınç',
                  value: '${data.pressureHpa} hPa',
                  subtext: Fmt.pressureNote(data.pressureHpa),
                  icon: LucideIcons.gauge,
                  // Deniz seviyesinde gözlenen aralığın büyük kısmı: 960–1060 hPa.
                  graphic: ArcGauge(
                    fraction: (data.pressureHpa - 960) / 100,
                    color: const Color(0xFF5856D6),
                    value: '${data.pressureHpa}',
                    unit: 'hPa',
                  ),
                ),
                MetricCard(
                  label: 'Görüş',
                  value: Fmt.visibility(data.visibilityKm),
                  subtext: Fmt.visibilityNote(data.visibilityKm),
                  icon: LucideIcons.eye,
                  graphic: ArcGauge(
                    fraction: (data.visibilityKm ?? 0) / 20,
                    color: const Color(0xFF30B0C7),
                    value: Fmt.visibility(data.visibilityKm),
                  ),
                ),
                MetricCard(
                  label: 'Hissedilen',
                  value: '${data.feelsLike}°',
                  subtext: Fmt.feelsLikeNote(data.temp, data.feelsLike),
                  icon: LucideIcons.thermometer,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.sunrise,
                        size: 16,
                        color: AppColors.accentIcon,
                      ),
                      SizedBox(width: 6),
                      Text('GÜN DOĞUMU VE BATIMI', style: AppText.overline),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SunArc(
                    sunrise: data.sunrise,
                    sunset: data.sunset,
                    timezoneOffset: data.timezoneOffset,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Hava durumu verisi: ${data.source}',
              textAlign: TextAlign.center,
              style: AppText.caption,
            ),
          ].animate(interval: 40.ms).fadeIn(duration: 250.ms),
        ),
      ),
    );
  }
}
