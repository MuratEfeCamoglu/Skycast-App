import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/formatters.dart';
import '../core/weather_condition.dart';
import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import '../widgets/city_app_bar.dart';
import '../widgets/metric_card.dart';
import '../widgets/place_backdrop.dart';
import '../controllers/weather_controller.dart';
import '../data/provinces.dart';
import '../widgets/district_weather_list.dart';
import '../widgets/province_picker.dart';

// ==========================================
// 1. WEATHER SCREEN WIDGET (ANA EKRAN)
// ==========================================
class WeatherScreen extends StatelessWidget {
  final WeatherData data;
  final GeoPlace place;
  final bool isLoading;

  /// İl seçiciden ya da ilçe listesinden seçilen konumu yükler.
  final ValueChanged<GeoPlace> onSelectPlace;
  final Future<List<DistrictWeather>> Function(Province) loadDistricts;

  const WeatherScreen({
    super.key,
    required this.data,
    required this.place,
    required this.onSelectPlace,
    required this.loadDistricts,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final province = provinceFor(place);
    final pickerLabel = province == null || province.name == place.name
        ? place.name
        : '${place.name}, ${province.name}';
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
            const SizedBox(height: 12),

            // Seçili il (dokununca 81 il listesi)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ProvincePickerButton(
                  label: pickerLabel,
                  selected: province,
                  onSelected: (p) => onSelectPlace(
                    GeoPlace(
                      name: p.name,
                      lat: p.lat,
                      lon: p.lon,
                      country: 'TR',
                      state: p.name,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 1. WeatherHero Alanı
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: WeatherHero(data: data, place: place),
            ),
            const SizedBox(height: 20),

            // İlçelerin anlık hava durumu
            if (province != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: DistrictWeatherList(
                  province: province,
                  current: place,
                  load: loadDistricts,
                  onSelect: onSelectPlace,
                ),
              ),
              const SizedBox(height: 20),
            ],

            // 2. Saatlik Tahmin Listesi
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Önümüzdeki 24 Saat', style: AppText.sectionTitle),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 120,
                    child: data.hourly.isEmpty
                        ? const Center(
                            child: Text('Veri yok', style: AppText.caption),
                          )
                        : ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: data.hourly.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, idx) {
                              final hour = data.hourly[idx];
                              // İlk item (Şimdi) vurgulansın
                              final isHighlighted = idx == 0;
                              return _HourlyCard(
                                hour: hour,
                                isHighlighted: isHighlighted,
                                animDelay: idx * 50,
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 3. Sıcaklık Grafiği
            if (data.hourly.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: TemperatureChart(hourlyData: data.hourly),
              ),
            const SizedBox(height: 20),

            // 4. Detay Kartları Izgarası
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: _buildDetailGrid(data),
            ),
            const SizedBox(height: 20),

            // 5. Harita Önizleme Kartı
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: _MapCard(data: data),
            ),
            const SizedBox(height: 16),
            Text(
              'Hava durumu verisi: ${data.source}',
              textAlign: TextAlign.center,
              style: AppText.caption,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailGrid(WeatherData data) {
    return MetricGrid(
      children: [
        MetricCard(
          label: 'Rüzgar',
          value: Fmt.windSpeed(data.windKmh),
          subtext: Fmt.windNote(data.windKmh, data.windDirection),
          icon: LucideIcons.wind,
        ),
        MetricCard(
          label: 'Nem',
          value: '%${data.humidity}',
          subtext: Fmt.dewPointNote(data.dewPoint),
          icon: LucideIcons.droplets,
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
          label: 'Görüş',
          value: Fmt.visibility(data.visibilityKm),
          subtext: Fmt.visibilityNote(data.visibilityKm),
          icon: LucideIcons.eye,
        ),
      ],
    );
  }
}

// ==========================================
// Saatlik Kart Bileşeni
// ==========================================
class _HourlyCard extends StatelessWidget {
  final HourlyForecast hour;
  final bool isHighlighted;
  final int animDelay;

  const _HourlyCard({
    required this.hour,
    required this.isHighlighted,
    required this.animDelay,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
          width: 80,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            color: isHighlighted ? AppColors.primary : AppColors.surface,
            borderRadius: AppRadius.lgAll,
            border: Border.all(
              color: isHighlighted ? AppColors.primary : AppColors.border,
            ),
            boxShadow: isHighlighted
                ? AppShadows.raised(AppColors.primary)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                hour.time,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: isHighlighted ? Colors.white : AppColors.textSecondary,
                ),
              ),
              Icon(
                hour.condition.icon(isNight: hour.isNight),
                size: 22,
                color: isHighlighted
                    ? Colors.white
                    : hour.condition.color(isNight: hour.isNight),
                semanticLabel: hour.condition.label(isNight: hour.isNight),
              ),
              Text(
                '${hour.temp}°',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isHighlighted ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 200.ms, delay: animDelay.ms)
        .moveX(begin: 20, end: 0, duration: 200.ms, delay: animDelay.ms);
  }
}

// ==========================================
// Harita Kartı
// ==========================================
class _MapCard extends StatelessWidget {
  final WeatherData data;
  const _MapCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final mapUrl =
        'https://static-maps.yandex.ru/1.x/?lang=tr_TR&ll=${data.lon},${data.lat}&z=11&l=map&size=450,250';

    return Container(
      height: 190,
      decoration: BoxDecoration(
        borderRadius: AppRadius.lgAll,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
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
                    child: Icon(LucideIcons.map, size: 48, color: Colors.blue),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.4),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: Center(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final url = Uri.parse(
                      'https://www.openstreetmap.org/#map=13/${data.lat}/${data.lon}',
                    );
                    try {
                      await launchUrl(
                        url,
                        mode: LaunchMode.externalApplication,
                      );
                    } catch (_) {
                      await launchUrl(url, mode: LaunchMode.platformDefault);
                    }
                  },
                  icon: const Icon(LucideIcons.externalLink, size: 16),
                  label: const Text(
                    'Yağış Haritasını Keşfet',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    elevation: 6,
                    shadowColor: Colors.blue.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 2. SUB-COMPONENT: WEATHER HERO WIDGET
// ==========================================
class WeatherHero extends StatelessWidget {
  final WeatherData data;
  final GeoPlace place;

  const WeatherHero({super.key, required this.data, required this.place});

  Widget _animatedIcon() {
    final icon = Icon(
      data.condition.icon(isNight: data.isNight),
      size: 60,
      color: Colors.white,
      semanticLabel: data.condition.label(isNight: data.isNight),
      shadows: [
        Shadow(color: Colors.white.withValues(alpha: 0.5), blurRadius: 15),
      ],
    );
    return switch (data.condition) {
      WeatherCondition.clear when !data.isNight =>
        icon
            .animate(onPlay: (c) => c.repeat())
            .rotate(duration: 4.seconds, curve: Curves.linear),
      WeatherCondition.rain =>
        icon
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveY(
              begin: -3,
              end: 3,
              duration: 2.seconds,
              curve: Curves.easeInOut,
            ),
      WeatherCondition.storm =>
        icon
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveY(
              begin: -2,
              end: 2,
              duration: 1.seconds,
              curve: Curves.easeInOut,
            ),
      WeatherCondition.snow =>
        icon
            .animate(onPlay: (c) => c.repeat())
            .rotate(duration: 6.seconds, curve: Curves.linear),
      _ =>
        icon
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .moveX(
              begin: -5,
              end: 5,
              duration: 3.seconds,
              curve: Curves.easeInOut,
            ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    // Ekran yüksekliğinin %42'si kadar hero, min 320, max 440
    final heroHeight = (screenHeight * 0.44).clamp(340.0, 460.0);

    return Container(
          height: heroHeight,
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgAll,
            boxShadow: AppShadows.raised(
              data.condition.gradient(isNight: data.isNight).first,
            ),
          ),
          child: PlaceBackdrop(
            place: place,
            condition: data.condition,
            isNight: data.isNight,
            borderRadius: AppRadius.lgAll,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: Stack(
                children: [
                  Column(
                    children: [
                      // Tarih ve Şehir
                      Text(
                        Fmt.todayLabel(),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          data.city,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Spacer(),

                      // İkon ve Sıcaklık
                      _animatedIcon(),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${data.temp}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 76,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -4,
                              height: 1,
                            ),
                          ),
                          const Text(
                            '°',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 42,
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.condition.label(isNight: data.isNight),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Text(
                          'Hissedilen ${data.feelsLike}°',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Spacer(),

                      // Alt satır: En Y / En D
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.only(top: 12),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _HighLowItem(
                              label: 'En Yüksek',
                              value: '${data.high}°',
                            ),
                            const SizedBox(width: 40),
                            _HighLowItem(
                              label: 'En Düşük',
                              value: '${data.low}°',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        )
        .animate()
        .fadeIn(duration: 400.ms)
        .moveY(begin: 20, end: 0, duration: 400.ms);
  }
}

class _HighLowItem extends StatelessWidget {
  final String label;
  final String value;
  const _HighLowItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

// ==========================================
// 3. SUB-COMPONENT: TEMPERATURE CHART WIDGET
// ==========================================
class TemperatureChart extends StatelessWidget {
  final List<HourlyForecast> hourlyData;

  const TemperatureChart({super.key, required this.hourlyData});

  @override
  Widget build(BuildContext context) {
    final List<FlSpot> spots = [];
    double minTemp = 99;
    double maxTemp = -99;

    for (int i = 0; i < hourlyData.length; i++) {
      final t = hourlyData[i].temp.toDouble();
      spots.add(FlSpot(i.toDouble(), t));
      if (t < minTemp) minTemp = t;
      if (t > maxTemp) maxTemp = t;
    }

    return Container(
      height: 200,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'SICAKLIK GRAFİĞİ',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.1,
                ),
              ),
              Row(children: [_buildLegendBadge(AppColors.primary, 'Sıcaklık')]),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: AppColors.border, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) => Text(
                        '${value.round()}°',
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.grey,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: (hourlyData.length - 1).toDouble(),
                minY: minTemp - 2,
                maxY: maxTemp + 2,
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    color: AppColors.primary,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, bar, index) =>
                          FlDotCirclePainter(
                            radius: 3,
                            color: AppColors.primary,
                            strokeWidth: 2,
                            strokeColor: Colors.white,
                          ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.primary.withValues(alpha: 0.25),
                          AppColors.primary.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                hourlyData.first.time,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              Text(
                hourlyData.length > 4
                    ? hourlyData[hourlyData.length ~/ 2].time
                    : '',
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              Text(
                hourlyData.last.time,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendBadge(Color color, String text) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.bold,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}
