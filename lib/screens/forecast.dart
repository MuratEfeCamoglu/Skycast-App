import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../core/formatters.dart';
import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import '../widgets/city_app_bar.dart';
import '../widgets/day_forecast_tile.dart';
import '../widgets/metric_card.dart';

// ==========================================
// 1. FORECAST SCREEN WIDGET
// ==========================================

class ForecastScreen extends StatelessWidget {
  final WeatherData data;
  final bool isLoading;

  const ForecastScreen({super.key, required this.data, this.isLoading = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CityAppBar(title: data.city, isLoading: isLoading),
      body: SingleChildScrollView(
        // Yüzen sekme çubuğu kadar boşluk (Scaffold.extendBody).
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),

            // Bugün Özeti Hero Kartı
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: _TodayHeroCard(data: data),
            ),
            const SizedBox(height: 20),

            // 5 Günlük Tahmin Başlığı ve Listesi
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('5 Günlük Tahmin', style: AppText.sectionTitle),
                  const SizedBox(height: 14),
                  data.daily.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                              'Tahmin verisi yok',
                              style: AppText.caption,
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: data.daily.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            return DayForecastTile(
                                  day: data.daily[idx],
                                  isActive: idx == 0,
                                )
                                .animate()
                                .fadeIn(duration: 250.ms, delay: (idx * 50).ms)
                                .moveY(
                                  begin: 10,
                                  end: 0,
                                  duration: 250.ms,
                                  delay: (idx * 50).ms,
                                );
                          },
                        ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Alt Detay Kartları
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Row(
                children: [
                  Expanded(
                    child: MetricCard(
                      label: 'Yağış İhtimali',
                      value: '%${data.rainProbability}',
                      icon: LucideIcons.cloudRain,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MetricCard(
                      label: 'Rüzgar Hızı',
                      value: Fmt.windSpeed(data.windKmh),
                      subtext: Fmt.windNote(data.windKmh, data.windDirection),
                      icon: LucideIcons.wind,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// Bugün Hero Kartı
// ==========================================
class _TodayHeroCard extends StatelessWidget {
  final WeatherData data;
  const _TodayHeroCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: data.condition.gradient(isNight: data.isNight),
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: AppRadius.lgAll,
            boxShadow: AppShadows.raised(AppColors.primary),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sıcaklık ve Durum
              Text(
                Fmt.todayLabel(),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${data.temp}°',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 64,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -2,
                  height: 1.1,
                ),
              ),
              Text(
                data.condition.label(isNight: data.isNight),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),
              // En Yüksek / En Düşük
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _StatChip(
                      icon: LucideIcons.arrowUp,
                      label: 'En Y.',
                      value: '${data.high}°',
                    ),
                    const SizedBox(width: 32),
                    _StatChip(
                      icon: LucideIcons.arrowDown,
                      label: 'En D.',
                      value: '${data.low}°',
                    ),
                    const SizedBox(width: 32),
                    _StatChip(
                      icon: LucideIcons.droplets,
                      label: 'Nem',
                      value: '%${data.humidity}',
                    ),
                  ],
                ),
              ),
            ],
          ),
        )
        .animate()
        .scale(
          duration: 300.ms,
          begin: const Offset(0.95, 0.95),
          curve: Curves.easeOut,
        )
        .fadeIn();
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 12, color: Colors.white60),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
