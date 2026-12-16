import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/weather_models.dart';
import '../theme/app_theme.dart';

/// Günlük tahmin satırı: gün, durum ikonu, en düşük–en yüksek bandı.
/// Dokununca o günün saat başı dökümü açılır.
class DayForecastTile extends StatefulWidget {
  const DayForecastTile({
    super.key,
    required this.day,
    required this.rangeMin,
    required this.rangeMax,
  });

  final DailyForecast day;

  /// Tüm günlerin en düşüğü / en yükseği: bantlar aynı ölçekte çizilir.
  final int rangeMin;
  final int rangeMax;

  @override
  State<DayForecastTile> createState() => _DayForecastTileState();
}

class _DayForecastTileState extends State<DayForecastTile> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final canOpen = day.hours.isNotEmpty;
    return Container(
      decoration: cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            InkWell(
              onTap: canOpen ? () => setState(() => _open = !_open) : null,
              child: Semantics(
                button: canOpen,
                expanded: canOpen ? _open : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 56,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              day.day,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(day.date, style: AppText.caption),
                          ],
                        ),
                      ),
                      Icon(
                        day.condition.icon(),
                        color: day.condition.color(),
                        size: 22,
                        semanticLabel: day.isTrend
                            ? '${day.condition.label()}, uzun vadeli eğilim'
                            : day.condition.label(),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 30,
                        child: Text(
                          '${day.low}°',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _RangeBar(
                          low: day.low,
                          high: day.high,
                          min: widget.rangeMin,
                          max: widget.rangeMax,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 30,
                        child: Text(
                          '${day.high}°',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          LucideIcons.chevronDown,
                          size: 18,
                          color: canOpen
                              ? AppColors.textSecondary
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _open ? _HourStrip(hours: day.hours) : const SizedBox(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sıcaklık bandı: tüm haftanın aralığında bu günün düşük–yüksek kısmı.
class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.low,
    required this.high,
    required this.min,
    required this.max,
  });

  final int low, high, min, max;

  @override
  Widget build(BuildContext context) {
    final span = (max - min).clamp(1, 1 << 30).toDouble();
    final start = (low - min) / span;
    final end = (high - min) / span;
    return LayoutBuilder(
      builder: (context, c) => Container(
        height: 6,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Container(
            margin: EdgeInsets.only(left: c.maxWidth * start),
            // En az nokta kadar görünsün (düşük == yüksek).
            width: (c.maxWidth * (end - start)).clamp(6, c.maxWidth),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              gradient: const LinearGradient(
                colors: [Color(0xFF5AC8FA), Color(0xFFFF9500)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bir günün saat başı tahmini: saat, ikon, sıcaklık, yağış ihtimali.
class _HourStrip extends StatelessWidget {
  const _HourStrip({required this.hours});

  final List<HourlyForecast> hours;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            for (final h in hours)
              SizedBox(
                width: 48,
                child: Column(
                  children: [
                    Text(h.time, style: AppText.caption),
                    const SizedBox(height: 6),
                    Icon(
                      h.condition.icon(isNight: h.isNight),
                      size: 20,
                      color: h.condition.color(isNight: h.isNight),
                      semanticLabel: h.condition.label(isNight: h.isNight),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${h.temp}°',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      h.rainChance > 0 ? '%${h.rainChance}' : '',
                      style: AppText.caption.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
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
