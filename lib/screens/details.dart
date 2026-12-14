import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/formatters.dart';
import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import '../widgets/city_app_bar.dart';
import '../widgets/day_forecast_tile.dart';
import '../widgets/metric_card.dart';
import '../widgets/province_map.dart';
import '../data/provinces.dart';

// ==========================================
// DETAILS SCREEN
// ==========================================

class DetailsScreen extends StatelessWidget {
  final WeatherData data;
  final GeoPlace place;
  final bool isLoading;

  const DetailsScreen({
    super.key,
    required this.data,
    required this.place,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CityAppBar(title: data.city, isLoading: isLoading),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 28.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),

            // Ana Sıcaklık Göstergesi
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: _TemperatureHeader(data: data),
            ),
            const SizedBox(height: 20),

            // 2 Kolonlu Metrik Izgarası
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: _buildMetricGrid(data),
            ),
            const SizedBox(height: 20),

            // Türkiye haritasında il
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: _ProvinceMapCard(place: place),
            ),
            const SizedBox(height: 20),

            // Harita Kartı
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: _MapDetailCard(data: data),
            ),
            const SizedBox(height: 20),

            // 3 Günlük Tahmin
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Yakın Tahmin', style: AppText.sectionTitle),
                  const SizedBox(height: 12),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: data.daily.length > 3 ? 3 : data.daily.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      return DayForecastTile(
                        day: data.daily[idx],
                        showDetails: false,
                      ).animate().scale(
                        duration: 200.ms,
                        delay: (idx * 80).ms,
                        begin: const Offset(0.95, 0.95),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricGrid(WeatherData data) {
    return MetricGrid(
      children: [
        MetricCard(
          label: 'Nem',
          value: '%${data.humidity}',
          subtext: Fmt.dewPointNote(data.dewPoint),
          icon: LucideIcons.droplets,
        ),
        MetricCard(
          label: 'Rüzgar',
          value: Fmt.windSpeed(data.windKmh),
          subtext: Fmt.windNote(data.windKmh, data.windDirection),
          icon: LucideIcons.wind,
        ),
        MetricCard(
          label: 'UV İndeksi',
          value: data.uvIndex == null
              ? '—'
              : '${data.uvIndex} · ${Fmt.uvLabel(data.uvIndex!)}',
          subtext: Fmt.uvNote(data.uvIndex),
          icon: LucideIcons.sun,
        ),
        MetricCard(
          label: 'Basınç',
          value: '${data.pressureHpa} hPa',
          subtext: Fmt.pressureNote(data.pressureHpa),
          icon: LucideIcons.compass,
        ),
        MetricCard(
          label: 'Görüş',
          value: Fmt.visibility(data.visibilityKm),
          subtext: Fmt.visibilityNote(data.visibilityKm),
          icon: LucideIcons.eye,
        ),
        MetricCard(
          label: 'Hissedilen',
          value: '${data.feelsLike}°',
          subtext: Fmt.feelsLikeNote(data.temp, data.feelsLike),
          icon: LucideIcons.thermometer,
        ),
      ],
    );
  }
}

// ==========================================
// Sıcaklık Başlığı
// ==========================================
class _TemperatureHeader extends StatelessWidget {
  final WeatherData data;
  const _TemperatureHeader({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
          padding: const EdgeInsets.all(24),
          decoration: cardDecoration(),
          child: Column(
            children: [
              Text(
                Fmt.todayLabel(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textSecondary,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${data.temp}',
                    style: TextStyle(
                      fontSize: 80,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                      letterSpacing: -4,
                      height: 1,
                    ),
                  ),
                  Text(
                    '°',
                    style: TextStyle(
                      fontSize: 50,
                      fontWeight: FontWeight.w300,
                      color: Colors.blue.shade300,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                data.condition.label(isNight: data.isNight),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _Badge(
                    label: 'En Y: ${data.high}°',
                    color: Colors.orange.shade100,
                    textColor: Colors.orange.shade800,
                  ),
                  const SizedBox(width: 12),
                  _Badge(
                    label: 'En D: ${data.low}°',
                    color: Colors.blue.shade50,
                    textColor: Colors.blue.shade700,
                  ),
                ],
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 350.ms)
        .moveY(begin: 15, end: 0, duration: 350.ms);
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;
  const _Badge({
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: color, borderRadius: AppRadius.lgAll),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }
}

// ==========================================
// Harita Kartı
// ==========================================
/// Seçili ilin Türkiye haritasındaki yeri.
class _ProvinceMapCard extends StatelessWidget {
  const _ProvinceMapCard({required this.place});

  final GeoPlace place;

  @override
  Widget build(BuildContext context) {
    final province = provinceFor(place);
    final title = province?.name ?? place.name;
    final subtitle = province == null
        ? 'Türkiye dışında bir konum'
        : place.name == province.name
        ? 'Plaka ${province.plateCode}'
        : '${place.name} · Plaka ${province.plateCode}';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.mapPin,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppText.sectionTitle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(subtitle, style: AppText.caption),
            ],
          ),
          const SizedBox(height: 16),
          ProvinceMap(province: province),
        ],
      ),
    );
  }
}

class _MapDetailCard extends StatelessWidget {
  final WeatherData data;
  const _MapDetailCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final mapUrl =
        'https://static-maps.yandex.ru/1.x/?lang=tr_TR&ll=${data.lon},${data.lat}&z=10&l=map&size=450,250';

    return GestureDetector(
      onTap: () async {
        final url = Uri.parse(
          'https://www.openstreetmap.org/#map=13/${data.lat}/${data.lon}',
        );
        try {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        } catch (_) {
          await launchUrl(url, mode: LaunchMode.platformDefault);
        }
      },
      child: Container(
        height: 170,
        decoration: BoxDecoration(
          borderRadius: AppRadius.lgAll,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: AppRadius.lgAll,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.network(
                  mapUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.blue.shade50,
                    child: const Center(
                      child: Icon(
                        LucideIcons.map,
                        size: 48,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.5),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 16,
                left: 20,
                right: 20,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        LucideIcons.compass,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Yerel Tahmin Haritası',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        LucideIcons.externalLink,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
