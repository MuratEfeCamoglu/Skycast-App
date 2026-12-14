import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../controllers/weather_controller.dart';
import '../data/provinces.dart';
import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import 'animated_weather_icon.dart';
import 'district_weather_map.dart';

/// Seçili ilin ilçeleri ve anlık hava durumları, iOS "inset grouped" liste olarak.
/// Bir ilçeye dokunmak onu ana konum yapar.
class DistrictWeatherList extends StatefulWidget {
  const DistrictWeatherList({
    super.key,
    required this.province,
    required this.current,
    required this.load,
    required this.onSelect,
  });

  final Province province;

  /// Şu an gösterilen konum; listede işaretlenir.
  final GeoPlace current;
  final Future<List<DistrictWeather>> Function(Province) load;
  final ValueChanged<GeoPlace> onSelect;

  @override
  State<DistrictWeatherList> createState() => _DistrictWeatherListState();
}

class _DistrictWeatherListState extends State<DistrictWeatherList> {
  late Future<List<DistrictWeather>> _future;

  /// Uzun listelerde (İstanbul 39 ilçe) önce bu kadarı gösterilir.
  static const _collapsedCount = 8;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _future = widget.load(widget.province);
  }

  @override
  void didUpdateWidget(DistrictWeatherList old) {
    super.didUpdateWidget(old);
    if (old.province.plate != widget.province.plate) {
      _future = widget.load(widget.province);
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                '${widget.province.name} İlçeleri',
                style: AppText.sectionTitle,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<DistrictWeather>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const _Placeholder(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }
            final items = snap.data ?? const [];
            if (items.isEmpty) {
              return const _Placeholder(
                child: Text('İlçe bilgisi yok', style: AppText.caption),
              );
            }
            final noWeather = items.every((i) => i.weather == null);
            final shown = _expanded || items.length <= _collapsedCount + 2
                ? items
                : items.take(_collapsedCount).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (noWeather)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8, left: 4),
                    child: Text(
                      'İlçe hava durumu şu an alınamadı.',
                      style: AppText.caption,
                    ),
                  ),
                // İl haritası: ilçe sınırları ve her ilçenin hava simgesi
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: cardDecoration(),
                  child: DistrictWeatherMap(
                    items: items,
                    current: widget.current,
                    onSelect: widget.onSelect,
                  ),
                ),
                const SizedBox(height: 12),
                DecoratedBox(
                  decoration: cardDecoration(),
                  child: Column(
                    children: [
                      for (final (i, item) in shown.indexed)
                        _DistrictRow(
                          item: item,
                          selected: item.district.matches(widget.current),
                          showDivider: i < shown.length - 1,
                          onTap: () => widget.onSelect(item.district.toPlace()),
                        ),
                    ],
                  ),
                ),
                if (shown.length < items.length || _expanded)
                  Align(
                    child: TextButton(
                      onPressed: () => setState(() => _expanded = !_expanded),
                      child: Text(
                        _expanded
                            ? 'Daha az göster'
                            : 'Tüm ${items.length} ilçeyi göster',
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DistrictRow extends StatelessWidget {
  const _DistrictRow({
    required this.item,
    required this.selected,
    required this.showDivider,
    required this.onTap,
  });

  final DistrictWeather item;
  final bool selected;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final w = item.weather;
    return Semantics(
      button: true,
      selected: selected,
      label: [
        item.district.name,
        if (w != null)
          '${w.temp} derece, ${w.condition.label(isNight: w.isNight)}',
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.fromLTRB(0, 10, 16, 10),
            decoration: BoxDecoration(
              border: showDivider
                  ? const Border(
                      bottom: BorderSide(
                        color: AppColors.separator,
                        width: 0.5,
                      ),
                    )
                  : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.district.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      letterSpacing: -0.4,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                if (w != null) ...[
                  // Haritadaki simgenin durağan hali (liste sakin kalsın).
                  AnimatedWeatherIcon(
                    condition: w.condition,
                    isNight: w.isNight,
                    size: 26,
                    animate: false,
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${w.temp}°',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ] else
                  const Text('—', style: AppText.caption),
                const SizedBox(width: 6),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: AppColors.separator,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    height: 96,
    alignment: Alignment.center,
    decoration: cardDecoration(),
    child: child,
  );
}
