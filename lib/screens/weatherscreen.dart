import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../widgets/animated_weather_icon.dart';
import '../widgets/hourly_chart.dart';
import '../core/formatters.dart';
import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import '../theme/weather_ambience.dart';
import '../widgets/city_app_bar.dart';
import '../widgets/metric_card.dart';
import '../widgets/place_backdrop.dart';
import '../controllers/weather_controller.dart';
import '../data/provinces.dart';
import '../widgets/district_weather_list.dart';
import '../widgets/district_weather_map.dart' show MapGestureNotification;
import '../widgets/province_picker.dart';

// ==========================================
// 1. WEATHER SCREEN WIDGET (ANA EKRAN)
// ==========================================
class WeatherScreen extends StatelessWidget {
  final WeatherData data;
  final GeoPlace place;
  final bool isLoading;

  /// Aşağı çekince yeniden yükler.
  final Future<void> Function() onRefresh;

  /// İl seçiciden ya da ilçe listesinden seçilen konumu yükler.
  final ValueChanged<GeoPlace> onSelectPlace;
  final Future<List<DistrictWeather>> Function(Province) loadDistricts;

  const WeatherScreen({
    super.key,
    required this.data,
    required this.place,
    required this.onSelectPlace,
    required this.loadDistricts,
    required this.onRefresh,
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
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: _MapAwareScroll(
          builder: (physics) => SingleChildScrollView(
            physics: physics,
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

                // Saatlik sıcaklık (çizgi) + yağış ihtimali (çubuk)
                if (data.hourly.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: HourlyChart(hourly: data.hourly),
                  ),
                const SizedBox(height: 20),

                // 4. Detay Kartları Izgarası
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: _buildDetailGrid(data),
                ),
                const SizedBox(height: 20),

                Text(
                  'Hava durumu verisi: ${data.source}',
                  textAlign: TextAlign.center,
                  style: AppText.caption,
                ),
              ],
            ),
          ),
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

/// Yakınlaştırılmış ilçe haritasına dokunulurken sayfa kaydırmayı durdurur;
/// böylece sürükleme sayfayı değil haritayı gezdirir.
class _MapAwareScroll extends StatefulWidget {
  const _MapAwareScroll({required this.builder});

  final Widget Function(ScrollPhysics physics) builder;

  @override
  State<_MapAwareScroll> createState() => _MapAwareScrollState();
}

class _MapAwareScrollState extends State<_MapAwareScroll> {
  bool _locked = false;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<MapGestureNotification>(
      onNotification: (n) {
        if (n.active != _locked) setState(() => _locked = n.active);
        return true;
      },
      child: widget.builder(
        _locked
            ? const NeverScrollableScrollPhysics()
            : const AlwaysScrollableScrollPhysics(),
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

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    // Ekran yüksekliğinin %42'si kadar hero, min 320, max 440
    final heroHeight = (screenHeight * 0.44).clamp(340.0, 460.0);

    return Container(
          // En az bu kadar; küçük ekranda içerik sığmazsa uzar (taşma yok).
          constraints: BoxConstraints(minHeight: heroHeight),
          decoration: SnowCapDecoration(
            base: BoxDecoration(
              borderRadius: AppRadius.lgAll,
              boxShadow: AppShadows.raised(
                data.condition.gradient(isNight: data.isNight).first,
              ),
            ),
          ),
          child: PlaceBackdrop(
            gallery: true,
            place: place,
            condition: data.condition,
            isNight: data.isNight,
            borderRadius: AppRadius.lgAll,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: IntrinsicHeight(
                child: Column(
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
                    AnimatedWeatherIcon(
                      condition: data.condition,
                      isNight: data.isNight,
                      size: 72,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Eski değerden yeniye sayarak geçer.
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: data.temp.toDouble()),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (_, t, _) => Text(
                            '${t.round()}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 76,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -4,
                              height: 1,
                            ),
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
