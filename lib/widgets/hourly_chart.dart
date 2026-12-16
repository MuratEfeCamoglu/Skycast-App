import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/weather_models.dart';
import '../theme/app_theme.dart';

/// Saatlik tahmin: çizgi = sıcaklık, çubuk = yağış ihtimali, altta saat ve durum ikonu.
/// Saat başı 25 nokta (Şimdi + 24 saat) yatay kaydırılır.
///
/// fl_chart'ta birleşik grafik yok: çubuk ve çizgi grafiği üst üste çizilir.
/// İkisi de aynı kenar boşluklarını ayırır; çizginin x aralığı (-0.5 … n-0.5)
/// `spaceAround` çubuk merkezleriyle birebir örtüşür.
class HourlyChart extends StatelessWidget {
  const HourlyChart({super.key, required this.hourly});

  final List<HourlyForecast> hourly;

  static const _left = 30.0;
  static const _bottom = 44.0;

  /// Bir saatin genişliği: etiket ve ikon rahat okunsun.
  static const _hourWidth = 46.0;
  static Color get _rainColor => AppColors.accentIcon;

  @override
  Widget build(BuildContext context) {
    final temps = hourly.map((h) => h.temp);
    final minT = temps.reduce((a, b) => a < b ? a : b) - 2.0;
    final maxT = temps.reduce((a, b) => a > b ? a : b) + 2.0;
    final n = hourly.length;

    final hiddenTitles = AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: _bottom,
        getTitlesWidget: (_, __) => const SizedBox.shrink(),
      ),
    );
    const none = AxisTitles(sideTitles: SideTitles(showTitles: false));

    return Container(
      height: 240,
      padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Padding(
                padding: EdgeInsets.only(left: 4),
                child: Text('ÖNÜMÜZDEKİ 24 SAAT', style: AppText.overline),
              ),
              const Spacer(),
              _legend(AppColors.primary, 'Sıcaklık'),
              const SizedBox(width: 10),
              _legend(_rainColor, 'Yağış %'),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: (n * _hourWidth + _left).clamp(
                    box.maxWidth,
                    double.infinity,
                  ),
                  child: _chart(minT, maxT, n, hiddenTitles, none),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chart(
    double minT,
    double maxT,
    int n,
    AxisTitles hiddenTitles,
    AxisTitles none,
  ) {
    return Stack(
      children: [
        BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            minY: 0,
            maxY: 100,
            barTouchData: BarTouchData(enabled: false),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: none,
              rightTitles: none,
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: _left,
                  getTitlesWidget: (_, __) => const SizedBox.shrink(),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: _bottom,
                  getTitlesWidget: (v, meta) => _hourLabel(v.toInt()),
                ),
              ),
            ),
            barGroups: [
              for (final (i, h) in hourly.indexed)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: h.rainChance.toDouble(),
                      width: 10,
                      color: _rainColor.withValues(alpha: 0.35),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        _Reveal(
          key: ValueKey(hourly),
          child: LineChart(
            LineChartData(
              minX: -0.5,
              maxX: n - 0.5,
              minY: minT,
              maxY: maxT,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: AppColors.border, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: none,
                rightTitles: none,
                bottomTitles: hiddenTitles,
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: _left,
                    getTitlesWidget: (v, meta) =>
                        // Kenardaki (min/max) etiketler kesik görünür.
                        v == meta.min || v == meta.max
                        ? const SizedBox.shrink()
                        : Text('${v.round()}°', style: AppText.caption),
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => AppColors.textPrimary,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem(
                        '${hourly[s.x.toInt()].time}\n'
                        '${s.y.round()}° · %${hourly[s.x.toInt()].rainChance} yağış',
                        TextStyle(
                          // Koyu temada balon açık, yazı koyu.
                          color: AppColors.surface,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (final (i, h) in hourly.indexed)
                      FlSpot(i.toDouble(), h.temp.toDouble()),
                  ],
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: AppColors.primary,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _hourLabel(int i) {
    if (i < 0 || i >= hourly.length) return const SizedBox.shrink();
    final h = hourly[i];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        children: [
          Icon(
            h.condition.icon(isNight: h.isNight),
            size: 16,
            color: h.condition.color(isNight: h.isNight),
            semanticLabel: h.condition.label(isNight: h.isNight),
          ),
          const SizedBox(height: 4),
          Text(
            h.time,
            style: AppText.caption.copyWith(
              fontWeight: i == 0 ? FontWeight.w700 : null,
              color: i == 0 ? AppColors.textPrimary : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(Color color, String text) => Row(
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(text, style: AppText.caption),
    ],
  );
}

/// Çizgi soldan sağa çizilir (G8); yeni veride (yeni key) yeniden oynar.
class _Reveal extends StatelessWidget {
  const _Reveal({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => ClipRect(clipper: _WidthClip(t), child: child),
    child: child,
  );
}

class _WidthClip extends CustomClipper<Rect> {
  _WidthClip(this.t);

  final double t;

  // Bitince kırpma yok: tooltip grafiğin dışına taşabilir.
  @override
  Rect getClip(Size s) =>
      t >= 1 ? Rect.largest : Rect.fromLTWH(0, 0, s.width * t, s.height);

  @override
  bool shouldReclip(_WidthClip old) => old.t != t;
}
