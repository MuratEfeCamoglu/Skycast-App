import 'dart:math';

import 'package:flutter/material.dart';

import '../controllers/weather_controller.dart';
import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import 'animated_weather_icon.dart';

/// Seçili ilin ilçe sınırları; her ilçenin üstünde hareketli hava simgesi
/// ve sıcaklığı. İlçeye (ya da simgesine) dokunmak onu ana konum yapar.
/// İki parmakla yakınlaştırılabilir; simgeler yakınlaşınca büyümez, ayrışır.
class DistrictWeatherMap extends StatefulWidget {
  const DistrictWeatherMap({
    super.key,
    required this.items,
    required this.current,
    required this.onSelect,
  });

  final List<DistrictWeather> items;
  final GeoPlace current;
  final ValueChanged<GeoPlace> onSelect;

  @override
  State<DistrictWeatherMap> createState() => _DistrictWeatherMapState();
}

class _DistrictWeatherMapState extends State<DistrictWeatherMap>
    with SingleTickerProviderStateMixin {
  /// Bütün simgelerin ortak saati: 39 simge tek ticker.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: AnimatedWeatherIcon.period,
  );
  final _zoom = TransformationController();
  double _scale = 1;

  _Projection? _projection;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(() {
      final s = _zoom.value.getMaxScaleOnAxis();
      // Yalnızca etiket yoğunluğu eşiği değişince yeniden kur.
      if ((s - _scale).abs() > .05) setState(() => _scale = s);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void didUpdateWidget(DistrictWeatherMap old) {
    super.didUpdateWidget(old);
    if (!identical(old.items, widget.items)) {
      _projection = null;
      _zoom.value = Matrix4.identity();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty || items.every((i) => i.district.rings.isEmpty)) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final p = _projection =
            (_projection != null && _projection!.width == width)
            ? _projection
            : _Projection.fit(items, width);
        final selected = items.indexWhere(
          (i) => i.district.matches(widget.current),
        );
        final shown = _placeBadges(p!, items, selected, _scale);

        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox(
            width: width,
            height: p.height,
            child: Stack(
              children: [
                InteractiveViewer(
                  transformationController: _zoom,
                  minScale: 1,
                  maxScale: 6,
                  clipBehavior: Clip.none,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      final i = p.hit(d.localPosition);
                      if (i != null) {
                        widget.onSelect(items[i].district.toPlace());
                      }
                    },
                    child: SizedBox(
                      width: width,
                      height: p.height,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _DistrictPainter(
                                projection: p,
                                items: items,
                                selected: selected,
                              ),
                            ),
                          ),
                          for (final (i, density) in shown)
                            _Badge(
                              key: ValueKey(items[i].district.name),
                              at: p.labels[i],
                              item: items[i],
                              density: density,
                              inverseScale: 1 / _scale,
                              selected: i == selected,
                              clock: _clock,
                              phase: (i * .37) % 1,
                              onTap: () =>
                                  widget.onSelect(items[i].district.toPlace()),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (shown.length < items.length)
                  Positioned(
                    left: 8,
                    bottom: 6,
                    child: IgnorePointer(
                      child: Text(
                        '${items.length - shown.length} ilçe için yakınlaştırın',
                        style: const TextStyle(
                          fontSize: 9,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                const Positioned(
                  right: 8,
                  bottom: 6,
                  child: IgnorePointer(
                    child: Text(
                      '© OpenStreetMap katkıcıları',
                      style: TextStyle(
                        fontSize: 9,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Etiketin ne kadarı gösterilir.
enum _Density {
  /// Simge + sıcaklık + ilçe adı
  full,

  /// Simge + sıcaklık
  compact,

  /// Yalnızca simge
  icon,
}

/// Hangi ilçe etiketinin hangi ayrıntıda çizileceği.
///
/// Önce olabildiğince çok ilçeye yalnızca simge yerleştirilir (seçili ilçe, sonra
/// büyükten küçüğe); simge bile sığmayan gizlenir. Sonra yerleşenler aynı sırayla
/// yer kaldıkça sıcaklık ve ad alır. Yakınlaştırınca ([scale]) mesafeler açılır,
/// gizlenenler görünür.
List<(int, _Density)> _placeBadges(
  _Projection p,
  List<DistrictWeather> items,
  int selected,
  double scale,
) {
  // Ekran pikselinde yarım genişlik/yükseklik.
  Size half(int i, _Density d) => switch (d) {
    _Density.full => Size(max(25, items[i].district.name.length * 3), 18),
    _Density.compact => const Size(25, 11),
    _Density.icon => const Size(12, 12),
  };

  final order = [
    if (selected >= 0) selected,
    for (final i in List.generate(
      items.length,
      (i) => i,
    )..sort((a, b) => p.areas[b].compareTo(p.areas[a])))
      if (i != selected) i,
  ];
  final placed = <(int, _Density)>[];
  bool fits(int i, _Density d) {
    final hi = half(i, d);
    for (final (j, dj) in placed) {
      if (j == i) continue;
      final hj = half(j, dj);
      final delta = (p.labels[i] - p.labels[j]) * scale;
      if (delta.dx.abs() < hi.width + hj.width &&
          delta.dy.abs() < hi.height + hj.height) {
        return false;
      }
    }
    return true;
  }

  for (final i in order) {
    if (fits(i, _Density.icon)) placed.add((i, _Density.icon));
  }
  for (var k = 0; k < placed.length; k++) {
    final i = placed[k].$1;
    for (final d in [_Density.full, _Density.compact]) {
      if (fits(i, d)) {
        placed[k] = (i, d);
        break;
      }
    }
  }
  return placed;
}

/// İlçe sınırlarını kutuya sığdıran eşdikdörtgen izdüşüm
/// (boylam, merkez enlemin kosinüsüyle sıkıştırılır).
class _Projection {
  _Projection._(this.width, this.height, this.paths, this.labels, this.areas);

  final double width;
  final double height;
  final List<Path> paths;
  final List<Offset> labels;

  /// İlçe sınır kutusunun alanı (px²): büyük ilçelerin etiketi önce yerleşir.
  final List<double> areas;

  static const _pad = 14.0;

  factory _Projection.fit(List<DistrictWeather> items, double width) {
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    var latSum = 0.0, n = 0;
    for (final i in items) {
      for (final ring in i.district.rings) {
        for (final o in ring) {
          latSum += o.dy;
          n++;
        }
      }
    }
    final k = cos((n == 0 ? 39 : latSum / n) * pi / 180);
    Offset raw(double lon, double lat) => Offset(lon * k, -lat);
    for (final i in items) {
      for (final ring in i.district.rings) {
        for (final o in ring) {
          final p = raw(o.dx, o.dy);
          minX = min(minX, p.dx);
          maxX = max(maxX, p.dx);
          minY = min(minY, p.dy);
          maxY = max(maxY, p.dy);
        }
      }
    }
    final spanX = max(maxX - minX, 1e-6), spanY = max(maxY - minY, 1e-6);
    // Yüksekliği genişliğe göre ayarla; çok uzun iller ekranı doldurmasın.
    final height = ((width - 2 * _pad) * spanY / spanX + 2 * _pad).clamp(
      200.0,
      460.0,
    );
    final s = min((width - 2 * _pad) / spanX, (height - 2 * _pad) / spanY);
    final ox = (width - spanX * s) / 2, oy = (height - spanY * s) / 2;
    Offset px(double lon, double lat) {
      final p = raw(lon, lat);
      return Offset(ox + (p.dx - minX) * s, oy + (p.dy - minY) * s);
    }

    final paths = [
      for (final i in items)
        Path()
          ..fillType = PathFillType.evenOdd
          ..addPolygonList([
            for (final ring in i.district.rings)
              [for (final o in ring) px(o.dx, o.dy)],
          ]),
    ];
    final labels = [for (final i in items) px(i.district.lon, i.district.lat)];
    final areas = [
      for (final path in paths)
        path.getBounds().size.width * path.getBounds().size.height,
    ];
    return _Projection._(width, height, paths, labels, areas);
  }

  /// Dokunulan ilçenin sırası.
  int? hit(Offset p) {
    for (var i = 0; i < paths.length; i++) {
      if (paths[i].contains(p)) return i;
    }
    return null;
  }
}

extension on Path {
  void addPolygonList(List<List<Offset>> rings) {
    for (final r in rings) {
      if (r.length >= 3) addPolygon(r, true);
    }
  }
}

class _DistrictPainter extends CustomPainter {
  _DistrictPainter({
    required this.projection,
    required this.items,
    required this.selected,
  });

  final _Projection projection;
  final List<DistrictWeather> items;
  final int selected;

  static const _land = Color(0xFFF4F6F9);

  @override
  void paint(Canvas canvas, Size size) {
    final paths = projection.paths;
    // 1) Kalın gri kontur, 2) dolgu: ortak kenarlar örtülür, il dış hattı kalır.
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFB9C3CE)
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round;
    for (final p in paths) {
      canvas.drawPath(p, outline);
    }
    final fill = Paint();
    for (final (i, p) in paths.indexed) {
      final w = items[i].weather;
      final tint = w == null
          ? _land
          : Color.alphaBlend(
              w.condition.color(isNight: w.isNight).withValues(alpha: .16),
              _land,
            );
      fill.color = i == selected
          ? Color.alphaBlend(AppColors.primary.withValues(alpha: .22), tint)
          : tint;
      canvas.drawPath(p, fill);
    }
    // 3) İlçe sınırları
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round;
    for (final p in paths) {
      canvas.drawPath(p, border);
    }
    if (selected >= 0) {
      canvas.drawPath(
        paths[selected],
        Paint()
          ..style = PaintingStyle.stroke
          ..color = AppColors.primary
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_DistrictPainter old) =>
      old.projection != projection ||
      !identical(old.items, items) ||
      old.selected != selected;
}

/// İlçe merkezindeki hava etiketi: hareketli simge, sıcaklık, (yer varsa) ad.
class _Badge extends StatelessWidget {
  const _Badge({
    super.key,
    required this.at,
    required this.item,
    required this.density,
    required this.inverseScale,
    required this.selected,
    required this.clock,
    required this.phase,
    required this.onTap,
  });

  final Offset at;
  final DistrictWeather item;
  final _Density density;
  final double inverseScale;
  final bool selected;
  final Animation<double> clock;
  final double phase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final w = item.weather;
    const iconSize = 20.0;
    final fg = selected ? Colors.white : AppColors.textPrimary;

    final Widget content = w == null
        ? Text('—', style: TextStyle(color: fg, fontSize: 12))
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedWeatherIcon(
                condition: w.condition,
                isNight: w.isNight,
                size: iconSize,
                clock: clock,
                phase: phase,
              ),
              if (density != _Density.icon) ...[
                const SizedBox(width: 2),
                Text(
                  '${w.temp}°',
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          );

    final badge = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: density == _Density.icon ? 2 : 5,
            vertical: 1,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : Colors.white.withValues(alpha: .92),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: content,
        ),
        if (density == _Density.full)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              item.district.name,
              maxLines: 1,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.primary : AppColors.textSecondary,
                shadows: const [Shadow(color: Colors.white, blurRadius: 3)],
              ),
            ),
          ),
      ],
    );

    // Etiketin ortası ilçe merkezine otursun; yakınlaştırmada boyutu sabit kalsın.
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: FractionalTranslation(
        translation: const Offset(-.5, -.5),
        child: Transform.scale(
          scale: inverseScale,
          child: Semantics(
            button: true,
            selected: selected,
            label: [
              item.district.name,
              if (w != null)
                '${w.temp} derece, ${w.condition.label(isNight: w.isNight)}',
            ].join(', '),
            excludeSemantics: true,
            child: GestureDetector(onTap: onTap, child: badge),
          ),
        ),
      ),
    );
  }
}
