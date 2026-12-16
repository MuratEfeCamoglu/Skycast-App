import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/weather_condition.dart';
import '../theme/weather_ambience.dart';

/// Tüm uygulamanın üstünde, dokunmaları geçiren hava efektleri: güneş
/// ışığı, yıldızlar, bulutlar, yağmur, şimşek, kar ve sis.
///
/// [Ambience.current]'i izler. [enabled] kapalıysa ya da sistem/uygulama
/// "hareketi azalt" diyorsa hiçbir şey çizilmez; karın kartlarda birikmesi
/// ([SnowCover]) o durumda animasyonsuz uygulanır.
class WeatherEffects extends StatefulWidget {
  const WeatherEffects({super.key, required this.enabled});

  final bool enabled;

  @override
  State<WeatherEffects> createState() => _WeatherEffectsState();
}

class _WeatherEffectsState extends State<WeatherEffects>
    with SingleTickerProviderStateMixin {
  /// Kar birikimi: yağarken yavaşça artar, hava değişince çabuk erir.
  late final AnimationController _snow = AnimationController(vsync: this)
    ..addListener(() => SnowCover.depth.value = _snow.value);

  @override
  void initState() {
    super.initState();
    Ambience.current.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSnow();
  }

  @override
  void didUpdateWidget(WeatherEffects old) {
    super.didUpdateWidget(old);
    _syncSnow();
  }

  @override
  void dispose() {
    Ambience.current.removeListener(_changed);
    _snow.dispose();
    SnowCover.depth.value = 0;
    super.dispose();
  }

  void _changed() {
    setState(() {});
    _syncSnow();
  }

  void _syncSnow() {
    final snowing =
        widget.enabled &&
        Ambience.current.value?.condition == WeatherCondition.snow;
    final target = snowing ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _snow.value = target;
    } else if (_snow.value != target) {
      _snow.animateTo(
        target,
        duration: snowing
            ? const Duration(seconds: 9)
            : const Duration(milliseconds: 1200),
        curve: snowing ? Curves.easeOut : Curves.easeIn,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ambience = Ambience.current.value;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final show =
        widget.enabled &&
        ambience != null &&
        !MediaQuery.disableAnimationsOf(context);
    final fx = show ? _Fx.of(ambience) : null;

    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 1200),
          child: fx == null
              ? const SizedBox.expand(key: ValueKey('none'))
              : _EffectsLayer(key: ValueKey((fx, dark)), fx: fx, dark: dark),
        ),
      ),
    );
  }
}

/// Bir hava durumunun hangi katmanlardan oluştuğu.
@immutable
class _Fx {
  const _Fx({
    this.sun = false,
    this.stars = false,
    this.clouds = 0,
    this.rain = 0,
    this.flash = false,
    this.snow = false,
    this.fog = false,
  });

  final bool sun, stars, flash, snow, fog;

  /// Bulut yoğunluğu 0–1.
  final double clouds;

  /// Yağmur damlası sayısı.
  final int rain;

  factory _Fx.of(Ambience a) => switch (a.condition) {
    WeatherCondition.clear => _Fx(sun: !a.isNight, stars: a.isNight),
    WeatherCondition.partlyCloudy => _Fx(
      sun: !a.isNight,
      stars: a.isNight,
      clouds: 0.5,
    ),
    WeatherCondition.cloudy => const _Fx(clouds: 1),
    WeatherCondition.rain => const _Fx(clouds: 0.8, rain: 110),
    WeatherCondition.storm => const _Fx(clouds: 1, rain: 170, flash: true),
    WeatherCondition.snow => const _Fx(clouds: 0.5, snow: true),
    WeatherCondition.fog => const _Fx(fog: true, clouds: 0.3),
  };

  @override
  bool operator ==(Object other) =>
      other is _Fx &&
      other.sun == sun &&
      other.stars == stars &&
      other.flash == flash &&
      other.snow == snow &&
      other.fog == fog &&
      other.clouds == clouds &&
      other.rain == rain;

  @override
  int get hashCode => Object.hash(sun, stars, flash, snow, fog, clouds, rain);
}

class _EffectsLayer extends StatefulWidget {
  const _EffectsLayer({super.key, required this.fx, required this.dark});

  final _Fx fx;
  final bool dark;

  @override
  State<_EffectsLayer> createState() => _EffectsLayerState();
}

class _EffectsLayerState extends State<_EffectsLayer>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _time.value = elapsed.inMicroseconds / 1e6,
    )..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _EffectsPainter(widget.fx, widget.dark, _time),
    ),
  );
}

/// Parçacıklar sabit tohumdan üretilir; konumları yalnızca zamana bağlıdır
/// (karede bellek ayırma yok, durum tutulmaz).
class _EffectsPainter extends CustomPainter {
  _EffectsPainter(this.fx, this.dark, this.time) : super(repaint: time);

  final _Fx fx;
  final bool dark;
  final ValueNotifier<double> time;

  static final _rng = math.Random(7);
  static final List<double> _seeds = List.generate(
    1200,
    (_) => _rng.nextDouble(),
  );
  static final _points = Float32List(2 * 2 * 200);

  double _seed(int i) => _seeds[i % _seeds.length];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    if (fx.sun) _paintSun(canvas, size, t);
    if (fx.stars) _paintStars(canvas, size, t);
    if (fx.clouds > 0) _paintClouds(canvas, size, t);
    if (fx.fog) _paintFog(canvas, size, t);
    if (fx.rain > 0) _paintRain(canvas, size, t);
    if (fx.snow) _paintSnow(canvas, size, t);
    if (fx.flash) _paintFlash(canvas, size, t);
  }

  void _paintSun(Canvas canvas, Size size, double t) {
    final origin = Offset(size.width * 0.9, -size.height * 0.04);
    final reach = size.longestSide * 0.95;
    final warm = dark ? const Color(0xFFFFC56B) : const Color(0xFFFFB340);
    final pulse = 0.85 + 0.15 * math.sin(t * 0.8);

    canvas.drawCircle(
      origin,
      reach * 0.55,
      Paint()
        ..shader = ui.Gradient.radial(origin, reach * 0.55, [
          warm.withValues(alpha: (dark ? 0.22 : 0.26) * pulse),
          warm.withValues(alpha: 0),
        ]),
    );

    // Yavaş dönen ışık huzmeleri.
    final rays = Paint()
      ..shader = ui.Gradient.radial(origin, reach, [
        warm.withValues(alpha: dark ? 0.16 : 0.2),
        warm.withValues(alpha: 0),
      ]);
    const count = 7;
    final spin = t * 0.04;
    for (var i = 0; i < count; i++) {
      final a = math.pi * 0.52 + i * (math.pi * 0.55 / count) + spin % 0.3;
      final w = 0.035 + 0.02 * _seed(i);
      final shimmer = 0.6 + 0.4 * math.sin(t * 0.9 + i * 1.7);
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(
          origin.dx + math.cos(a - w) * reach,
          origin.dy + math.sin(a - w) * reach,
        )
        ..lineTo(
          origin.dx + math.cos(a + w) * reach,
          origin.dy + math.sin(a + w) * reach,
        )
        ..close();
      canvas.drawPath(path, rays..color = Color.fromRGBO(0, 0, 0, shimmer));
    }
  }

  void _paintStars(Canvas canvas, Size size, double t) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    final base = dark ? Colors.white : const Color(0xFF5C6BC0);
    for (var i = 0; i < 45; i++) {
      final x = _seed(i * 3) * size.width;
      final y = _seed(i * 3 + 1) * size.height * 0.45;
      final tw = 0.5 + 0.5 * math.sin(t * (0.8 + _seed(i * 3 + 2) * 1.6) + i);
      canvas.drawCircle(
        Offset(x, y),
        0.8 + _seed(i + 500) * 1.1,
        paint
          ..color = base.withValues(
            alpha: (dark ? 0.15 : 0.1) + tw * (dark ? 0.55 : 0.3),
          ),
      );
    }
  }

  void _paintClouds(Canvas canvas, Size size, double t) {
    final color = dark ? Colors.white : const Color(0xFF8E9AAF);
    final alpha = (dark ? 0.07 : 0.14) * fx.clouds;
    final paint = Paint()
      ..color = color.withValues(alpha: alpha)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28);
    final n = (3 + 3 * fx.clouds).round();
    for (var i = 0; i < n; i++) {
      final speed = 6 + _seed(i + 40) * 10;
      final span = size.width + 320;
      final x = (_seed(i + 20) * span + t * speed) % span - 160;
      final y = size.height * (0.02 + _seed(i + 60) * 0.22);
      final r = 50 + _seed(i + 80) * 50;
      canvas
        ..drawCircle(Offset(x, y), r, paint)
        ..drawCircle(Offset(x + r * 0.9, y + r * 0.15), r * 0.75, paint)
        ..drawCircle(Offset(x - r * 0.85, y + r * 0.2), r * 0.65, paint);
    }
  }

  void _paintFog(Canvas canvas, Size size, double t) {
    final color = dark ? Colors.white : const Color(0xFF9AA3AD);
    for (var i = 0; i < 4; i++) {
      final y = size.height * (0.15 + i * 0.22) + math.sin(t * 0.2 + i) * 18;
      final h = 90.0 + 40 * _seed(i + 90);
      final drift = math.sin(t * 0.12 + i * 2) * 40;
      final rect = Rect.fromLTWH(-60 + drift, y, size.width + 120, h);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            rect.topCenter,
            rect.bottomCenter,
            [
              color.withValues(alpha: 0),
              color.withValues(alpha: dark ? 0.09 : 0.14),
              color.withValues(alpha: 0),
            ],
            const [0, 0.5, 1],
          ),
      );
    }
  }

  void _paintRain(Canvas canvas, Size size, double t) {
    final n = math.min(fx.rain, _points.length ~/ 4);
    const wind = 0.18;
    for (var i = 0; i < n; i++) {
      final speed = 850 + _seed(i + 100) * 500;
      final len = 12 + _seed(i + 300) * 16;
      final span = size.height + len + 40;
      final y = (_seed(i + 200) * span + t * speed) % span - len;
      final x =
          (_seed(i) * (size.width + 80) + y * wind) % (size.width + 80) - 40;
      final j = i * 4;
      _points[j] = x;
      _points[j + 1] = y;
      _points[j + 2] = x - len * wind;
      _points[j + 3] = y + len;
    }
    canvas.drawRawPoints(
      ui.PointMode.lines,
      Float32List.sublistView(_points, 0, n * 4),
      Paint()
        ..color = (dark ? Colors.white : const Color(0xFF3D5A80)).withValues(
          alpha: dark ? 0.28 : 0.3,
        )
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintSnow(Canvas canvas, Size size, double t) {
    // Üç boy; her boy tek çizim çağrısı (yuvarlak uçlu noktalar).
    const perSize = 40;
    for (var s = 0; s < 3; s++) {
      final diameter = 2.6 + s * 2.0;
      var k = 0;
      for (var i = 0; i < perSize; i++) {
        final id = s * perSize + i;
        final speed = 28 + _seed(id + 400) * 30 + s * 14;
        final span = size.height + 20;
        final y = (_seed(id + 600) * span + t * speed) % span - 10;
        final sway = math.sin(t * (0.6 + _seed(id + 700)) + id) * 14;
        final x = (_seed(id + 800) * size.width + sway + t * 6) % size.width;
        _points[k++] = x;
        _points[k++] = y;
      }
      final pts = Float32List.sublistView(_points, 0, k);
      if (!dark) {
        // Açık zeminde kar tanesi kenarı belirgin olsun.
        canvas.drawRawPoints(
          ui.PointMode.points,
          pts,
          Paint()
            ..color = const Color(0xFF8FA6C1).withValues(alpha: 0.55)
            ..strokeWidth = diameter + 1.6
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.drawRawPoints(
        ui.PointMode.points,
        pts,
        Paint()
          ..color = Colors.white.withValues(alpha: dark ? 0.75 : 0.95)
          ..strokeWidth = diameter
          ..strokeCap = StrokeCap.round,
      );
    }

    // Ekranın dibinde biriken kar.
    final depth = SnowCover.depth.value;
    if (depth > 0.02) {
      final h = 12 * depth;
      final path = Path()..moveTo(0, size.height);
      for (var x = 0.0; x <= size.width + 24; x += 24) {
        final bump = h * (0.7 + 0.3 * math.sin(x * 0.05));
        path.quadraticBezierTo(
          x + 12,
          size.height - bump * 1.3,
          x + 24,
          size.height - bump,
        );
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      if (!dark) {
        canvas.drawPath(
          path.shift(const Offset(0, -1)),
          Paint()
            ..color = const Color(0xFF8FA6C1).withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
        );
      }
      canvas.drawPath(
        path,
        Paint()..color = Colors.white.withValues(alpha: dark ? 0.85 : 0.95),
      );
    }
  }

  void _paintFlash(Canvas canvas, Size size, double t) {
    final p = t % 7;
    final on = (p < 0.08) || (p > 0.18 && p < 0.26);
    if (!on) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Colors.white.withValues(alpha: dark ? 0.1 : 0.16),
    );
  }

  @override
  bool shouldRepaint(_EffectsPainter old) =>
      old.fx != fx || old.dark != dark || old.time != time;
}
