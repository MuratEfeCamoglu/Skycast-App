import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/provinces.dart';

/// `assets/turkey_provinces.json`: 81 ilin sadeleştirilmiş sınırları (Natural Earth, kamu malı).
/// Biçim: `{w, h, p: {"06": [[x,y,x,y,...], ...]}}`, koordinatlar w×h kutusunda.
class TurkeyMapData {
  TurkeyMapData._(this.size, this.shapes);

  final Size size;
  final Map<int, Path> shapes;

  static Future<TurkeyMapData>? _cache;

  static Future<TurkeyMapData> load([AssetBundle? bundle]) =>
      _cache ??= (bundle ?? rootBundle)
          .loadString('assets/turkey_provinces.json')
          .then(parse);

  static TurkeyMapData parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final shapes = <int, Path>{};
    (json['p'] as Map<String, dynamic>).forEach((code, rings) {
      final path = Path();
      for (final ring in (rings as List).cast<List>()) {
        path.addPolygon([
          for (var i = 0; i + 1 < ring.length; i += 2)
            Offset(
              (ring[i] as num).toDouble(),
              (ring[i + 1] as num).toDouble(),
            ),
        ], true);
      }
      shapes[int.parse(code)] = path;
    });
    return TurkeyMapData._(
      Size((json['w'] as num).toDouble(), (json['h'] as num).toDouble()),
      shapes,
    );
  }
}

/// Seçili ili vurgulayan Türkiye haritası. İl değişince renk çapraz geçişle kayar.
class ProvinceMap extends StatefulWidget {
  const ProvinceMap({
    super.key,
    required this.province,
    this.baseColor = const Color(0xFFE2E8F0),
    this.highlightColor = const Color(0xFF2563EB),
    this.borderColor = Colors.white,
  });

  /// Vurgulanacak il; yurt dışı konumlarda null (harita vurgusuz çizilir).
  final Province? province;
  final Color baseColor;
  final Color highlightColor;
  final Color borderColor;

  @override
  State<ProvinceMap> createState() => _ProvinceMapState();
}

class _ProvinceMapState extends State<ProvinceMap>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
    value: 1,
  );
  int? _previous;

  @override
  void didUpdateWidget(ProvinceMap old) {
    super.didUpdateWidget(old);
    if (old.province?.plate == widget.province?.plate) return;
    _previous = old.province?.plate;
    if (MediaQuery.of(context).disableAnimations) {
      _fade.value = 1;
    } else {
      _fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.province?.name;
    return Semantics(
      image: true,
      label: name == null
          ? 'Türkiye haritası'
          : 'Türkiye haritası, $name vurgulu',
      child: FutureBuilder<TurkeyMapData>(
        future: TurkeyMapData.load(DefaultAssetBundle.of(context)),
        builder: (context, snap) {
          final data = snap.data;
          if (data == null) return const SizedBox.shrink();
          return AspectRatio(
            aspectRatio: data.size.width / data.size.height,
            child: AnimatedBuilder(
              animation: _fade,
              builder: (context, _) => CustomPaint(
                painter: _MapPainter(
                  data: data,
                  current: widget.province?.plate,
                  previous: _previous,
                  t: Curves.easeInOut.transform(_fade.value),
                  base: widget.baseColor,
                  highlight: widget.highlightColor,
                  border: widget.borderColor,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({
    required this.data,
    required this.current,
    required this.previous,
    required this.t,
    required this.base,
    required this.highlight,
    required this.border,
  });

  final TurkeyMapData data;
  final int? current;
  final int? previous;
  final double t;
  final Color base;
  final Color highlight;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / data.size.width;
    canvas.save();
    canvas.scale(scale);
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = border
      ..strokeWidth = (size.width < 200 ? 0.4 : 0.8) / scale
      ..strokeJoin = StrokeJoin.round;
    data.shapes.forEach((plate, path) {
      fill.color = switch (plate) {
        _ when plate == current => Color.lerp(base, highlight, t)!,
        _ when plate == previous => Color.lerp(highlight, base, t)!,
        _ => base,
      };
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    });
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.t != t ||
      old.current != current ||
      old.previous != previous ||
      old.base != base ||
      old.highlight != highlight ||
      old.border != border;
}
