import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/weather_condition.dart';
import '../theme/weather_ambience.dart';

/// Tüm uygulamanın üstünde, dokunmaları geçiren hava efektleri: güneş
/// ışığı, ışık tozları, kuşlar, yıldızlar, kayan yıldız, ay, bulutlar,
/// rüzgâr, yağmur, cama vuran damlalar, şimşek, kar kristalleri ve sis.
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
    this.wind = false,
  });

  final bool sun, stars, flash, snow, fog, wind;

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
    WeatherCondition.cloudy => const _Fx(clouds: 1, wind: true),
    WeatherCondition.rain => const _Fx(clouds: 0.8, rain: 180),
    WeatherCondition.storm => const _Fx(
      clouds: 1,
      rain: 300,
      flash: true,
      wind: true,
    ),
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
      other.wind == wind &&
      other.clouds == clouds &&
      other.rain == rain;

  @override
  int get hashCode =>
      Object.hash(sun, stars, flash, snow, fog, wind, clouds, rain);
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

  /// 0→1→0: parçacığın belirip kaybolması.
  static double _fade(double p) => math.sin(p.clamp(0.0, 1.0) * math.pi);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    if (fx.sun) _paintSun(canvas, size, t);
    if (fx.stars) _paintStars(canvas, size, t);
    if (fx.clouds > 0) _paintClouds(canvas, size, t);
    if (fx.sun) _paintBirds(canvas, size, t);
    if (fx.fog) _paintFog(canvas, size, t);
    if (fx.wind) _paintWind(canvas, size, t);
    if (fx.rain > 0) {
      _paintRain(canvas, size, t);
      _paintSplashes(canvas, size, t);
      _paintGlassDrops(canvas, size, t);
    }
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

    // Mercek yansımaları: güneşten ekranın karşı köşesine dizilir.
    final axis = Offset(size.width * 0.1, size.height * 0.75) - origin;
    for (var i = 0; i < 4; i++) {
      final at =
          origin + axis * (0.3 + i * 0.19 + 0.012 * math.sin(t * 0.5 + i));
      final radius = 12.0 + 22 * _seed(i + 910);
      canvas.drawCircle(
        at,
        radius,
        Paint()..color = warm.withValues(alpha: (dark ? 0.07 : 0.12) * pulse),
      );
    }

    // Işıkta süzülen tozlar.
    final mote = Paint();
    for (var i = 0; i < 34; i++) {
      final life = (t * (0.05 + 0.05 * _seed(i + 930)) + _seed(i + 960)) % 1;
      final x = _seed(i + 990) * size.width + math.sin(t * 0.5 + i * 1.3) * 22;
      final y = size.height * (0.95 - 0.9 * _seed(i + 1020)) - life * 90;
      canvas.drawCircle(
        Offset(x, y),
        1.2 + 2.4 * _seed(i + 1050),
        mote..color = warm.withValues(alpha: _fade(life) * (dark ? 0.5 : 0.6)),
      );
    }
  }

  /// Ara sıra gökyüzünden geçen küçük kuş sürüsü.
  void _paintBirds(Canvas canvas, Size size, double t) {
    const period = 24.0;
    final p = (t % period) / 13;
    if (p > 1) return;
    final pass = t ~/ period;
    final paint = Paint()
      ..color = (dark ? Colors.white : const Color(0xFF3A4A5E)).withValues(
        alpha: 0.5 * _fade(p),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final lead = Offset(
      -40 + p * (size.width + 140),
      size.height * (0.12 + 0.18 * _seed(pass + 70)) - 40 * p,
    );
    for (var i = 0; i < 7; i++) {
      // V düzeni.
      final row = (i + 1) ~/ 2;
      final side = i.isEven ? 1 : -1;
      final at =
          lead +
          Offset(-15.0 * row, 9.0 * row * side + 3 * math.sin(t * 1.3 + i));
      final flap = 3.5 * math.sin(t * 7 + i * 0.9);
      canvas.drawPath(
        Path()
          ..moveTo(at.dx - 7, at.dy - flap)
          ..quadraticBezierTo(at.dx - 3, at.dy - 2, at.dx, at.dy)
          ..quadraticBezierTo(at.dx + 3, at.dy - 2, at.dx + 7, at.dy - flap),
        paint,
      );
    }
  }

  void _paintStars(Canvas canvas, Size size, double t) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    final base = dark ? Colors.white : const Color(0xFF5C6BC0);
    for (var i = 0; i < 90; i++) {
      final x = _seed(i * 3) * size.width;
      final y = _seed(i * 3 + 1) * size.height * 0.7;
      final tw = 0.5 + 0.5 * math.sin(t * (0.8 + _seed(i * 3 + 2) * 1.6) + i);
      canvas.drawCircle(
        Offset(x, y),
        0.8 + _seed(i + 500) * 1.1,
        paint
          ..color = base.withValues(
            alpha: (dark ? 0.15 : 0.12) + tw * (dark ? 0.6 : 0.42),
          ),
      );
    }

    // Ay ışığı ve hilal.
    final moon = Offset(size.width * 0.86, size.height * 0.13);
    final glow = dark ? const Color(0xFFCFD8FF) : const Color(0xFF7986CB);
    final halo = 130 + 10 * math.sin(t * 0.6);
    canvas.drawCircle(
      moon,
      halo,
      Paint()
        ..shader = ui.Gradient.radial(moon, halo, [
          glow.withValues(alpha: dark ? 0.24 : 0.22),
          glow.withValues(alpha: 0),
        ]),
    );
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: moon, radius: 17)),
        Path()..addOval(
          Rect.fromCircle(center: moon + const Offset(-8, -5), radius: 15),
        ),
      ),
      Paint()..color = glow.withValues(alpha: 0.6),
    );

    // Birkaç saniyede bir kayan yıldız.
    const period = 6.0;
    final p = (t % period) / 0.9;
    if (p < 1 && t > period) {
      final n = t ~/ period;
      final from = Offset(
        size.width * (0.25 + 0.75 * _seed(n * 7)),
        size.height * (0.05 + 0.3 * _seed(n * 7 + 1)),
      );
      final head = from + const Offset(-190, 105) * p;
      final tail = head + const Offset(76, -42);
      canvas.drawLine(
        head,
        tail,
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(head, tail, [
            base.withValues(alpha: 0.9 * _fade(p)),
            base.withValues(alpha: 0),
          ]),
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

    // Öndeki, kenarı belli pamuk bulutlar; daha hızlı geçer (derinlik).
    final puff = Paint()
      ..color = color.withValues(alpha: alpha * 1.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    for (var i = 0; i < 2 + (3 * fx.clouds).round(); i++) {
      final w = 70 + 70 * _seed(i + 1100);
      final span = size.width + 2 * w;
      final x =
          (_seed(i + 1110) * span + t * (13 + 12 * _seed(i + 1120))) % span - w;
      final y =
          size.height * (0.06 + 0.5 * _seed(i + 1130)) +
          5 * math.sin(t * 0.4 + i);
      canvas.drawPath(_cloud(Offset(x, y), w), puff);
    }
  }

  /// Tek parça siluet: üst üste binen daireler koyu leke bırakmaz.
  static Path _cloud(Offset c, double w) {
    final h = w * 0.3;
    var path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: w, height: h),
          Radius.circular(h / 2),
        ),
      );
    for (final (dx, r) in const [(-0.2, 0.17), (0.04, 0.24), (0.26, 0.14)]) {
      path = Path.combine(
        PathOperation.union,
        path,
        Path()..addOval(
          Rect.fromCircle(center: c + Offset(dx * w, -h * 0.4), radius: r * w),
        ),
      );
    }
    return path;
  }

  /// Bulutlu ve fırtınalı havada kıvrılarak esen rüzgâr çizgileri.
  void _paintWind(Canvas canvas, Size size, double t) {
    final color = dark ? Colors.white : const Color(0xFF6B7C93);
    for (var i = 0; i < 5; i++) {
      final cycle = t * (0.13 + 0.05 * _seed(i + 1140)) + _seed(i + 1150);
      final p = cycle % 1;
      final n = cycle.floor();
      final x = -120 + p * (size.width + 240);
      final y = size.height * (0.1 + 0.8 * _seed(i * 31 + n * 7));
      final len = 70 + 60 * _seed(i + 1160);
      final wave = 7 * math.sin(t * 1.6 + i);
      canvas.drawPath(
        Path()
          ..moveTo(x - len, y)
          ..cubicTo(x - len * 0.6, y - wave, x - len * 0.3, y + wave, x, y)
          ..quadraticBezierTo(x + 15, y - 3, x + 11, y - 12)
          ..quadraticBezierTo(x + 5, y - 17, x + 1, y - 10),
        Paint()
          ..color = color.withValues(alpha: _fade(p) * (dark ? 0.22 : 0.32))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _paintFog(Canvas canvas, Size size, double t) {
    final color = dark ? Colors.white : const Color(0xFF9AA3AD);
    for (var i = 0; i < 7; i++) {
      final y = size.height * (0.04 + i * 0.14) + math.sin(t * 0.2 + i) * 18;
      final h = 90.0 + 40 * _seed(i + 90);
      final drift = math.sin(t * 0.25 + i * 2) * 55;
      final rect = Rect.fromLTWH(-60 + drift, y, size.width + 120, h);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(
            rect.topCenter,
            rect.bottomCenter,
            [
              color.withValues(alpha: 0),
              color.withValues(alpha: dark ? 0.1 : 0.17),
              color.withValues(alpha: 0),
            ],
            const [0, 0.5, 1],
          ),
      );
    }
    // Bantların arasından süzülen sis öbekleri.
    for (var i = 0; i < 7; i++) {
      final r = 80 + 70 * _seed(i + 1170);
      final span = size.width + 2 * r;
      final x =
          (_seed(i + 1180) * span + t * (9 + 10 * _seed(i + 1190))) % span - r;
      final c = Offset(
        x,
        size.height * (0.1 + 0.85 * _seed(i * 13 + 5)) +
            12 * math.sin(t * 0.3 + i),
      );
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(c, r, [
            color.withValues(alpha: dark ? 0.12 : 0.22),
            color.withValues(alpha: 0),
          ]),
      );
    }
  }

  void _paintRain(Canvas canvas, Size size, double t) {
    // Üç derinlik: uzaktaki ince ve yavaş, yakındaki kalın ve hızlı.
    // Rüzgâr hamleleriyle eğim yavaşça değişir.
    final wind = (fx.flash ? 0.3 : 0.16) + 0.05 * math.sin(t * 0.35);
    final color = dark ? Colors.white : const Color(0xFF3D5A80);
    for (var layer = 0; layer < 3; layer++) {
      final n = math.min(
        fx.rain * const [5, 3, 2][layer] ~/ 10,
        _points.length ~/ 4,
      );
      final scale = 0.7 + layer * 0.45;
      for (var i = 0; i < n; i++) {
        final id = i + layer * 170;
        final speed = (700 + _seed(id + 100) * 350) * scale;
        final len = (11 + _seed(id + 300) * 12) * scale;
        final span = size.height + len + 40;
        final y = (_seed(id + 200) * span + t * speed) % span - len;
        final width = size.width + 80;
        final x = (_seed(id) * width - y * wind) % width - 40;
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
          ..color = color.withValues(alpha: 0.18 + layer * 0.09)
          ..strokeWidth = 0.9 + layer * 0.55
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// Ekranın alt kısmına düşen damlaların halkaları ve sıçraması.
  void _paintSplashes(Canvas canvas, Size size, double t) {
    final color = dark ? Colors.white : const Color(0xFF3D5A80);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < fx.rain ~/ 9; i++) {
      final cycle = t * (1.1 + 0.6 * _seed(i + 640)) + _seed(i + 660);
      final p = cycle % 1;
      final n = cycle.floor();
      final x = _seed(i * 17 + n * 5) * size.width;
      final y = size.height * (0.86 + 0.13 * _seed(i * 11 + n * 3));
      paint.color = color.withValues(alpha: 0.42 * (1 - p));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: 4 + 22 * p,
          height: 1.5 + 7 * p,
        ),
        paint,
      );
      if (p < 0.5) {
        final up = 9 * math.sin(p * 2 * math.pi);
        canvas
          ..drawCircle(Offset(x - 9 * p, y - up), 0.9, paint)
          ..drawCircle(Offset(x + 11 * p, y - up * 0.8), 0.9, paint);
      }
    }
  }

  /// Cama vurmuş gibi duran, sonra iz bırakarak kayan iri damlalar.
  void _paintGlassDrops(Canvas canvas, Size size, double t) {
    final edge = dark ? Colors.white : const Color(0xFF3D5A80);
    for (var i = 0; i < 16; i++) {
      final cycle = t * (0.07 + 0.05 * _seed(i + 700)) + _seed(i + 720);
      final p = cycle % 1;
      final n = cycle.floor();
      final r = 2.4 + 2.8 * _seed(i + 740);
      final x = _seed(i * 23 + n * 9) * size.width;
      final top = size.height * 0.85 * _seed(i * 19 + n * 13);
      // Önce durur, ağırlaşınca hızlanarak kayar.
      final slide = p < 0.5 ? 0.0 : math.pow((p - 0.5) * 2, 2) * 190;
      final at = Offset(x + math.sin(slide * 0.06) * 2, top + slide);
      final a = _fade(p);
      if (slide > 4) {
        final from = Offset(x, math.max(top, at.dy - 60));
        canvas.drawLine(
          from,
          at,
          Paint()
            ..strokeWidth = r * 0.9
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.linear(from, at, [
              edge.withValues(alpha: 0),
              edge.withValues(alpha: 0.16 * a),
            ]),
        );
      }
      final oval = Rect.fromCenter(center: at, width: 2 * r, height: 2.5 * r);
      canvas
        ..drawOval(oval, Paint()..color = edge.withValues(alpha: 0.2 * a))
        ..drawOval(
          oval,
          Paint()
            ..color = edge.withValues(alpha: 0.35 * a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        )
        ..drawCircle(
          at + Offset(-r * 0.3, -r * 0.45),
          r * 0.28,
          Paint()..color = Colors.white.withValues(alpha: 0.85 * a),
        );
    }
  }

  void _paintSnow(Canvas canvas, Size size, double t) {
    // Üç boy; her boy tek çizim çağrısı (yuvarlak uçlu noktalar).
    const perSize = 60;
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

    _paintCrystals(canvas, size, t);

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

  /// Yakından geçen, dönerek düşen altı kollu kar kristalleri.
  void _paintCrystals(Canvas canvas, Size size, double t) {
    for (var i = 0; i < 14; i++) {
      final r = 6 + 6 * _seed(i + 840);
      final span = size.height + 4 * r;
      final y =
          (_seed(i + 860) * span + t * (34 + 26 * _seed(i + 880))) % span -
          2 * r;
      final x =
          _seed(i + 900) * size.width +
          math.sin(t * (0.4 + 0.3 * _seed(i + 920)) + i) * 26;
      final path = Path();
      for (var arm = 0; arm < 6; arm++) {
        final a = arm * math.pi / 3;
        final dir = Offset(math.cos(a), math.sin(a));
        final tip = dir * r;
        path
          ..moveTo(0, 0)
          ..lineTo(tip.dx, tip.dy);
        for (final side in const [-1, 1]) {
          final b = a + side * math.pi / 4;
          final from = dir * (r * 0.55);
          final to = from + Offset(math.cos(b), math.sin(b)) * (r * 0.35);
          path
            ..moveTo(from.dx, from.dy)
            ..lineTo(to.dx, to.dy);
        }
      }
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(t * (0.3 + 0.5 * _seed(i + 940)) * (i.isEven ? 1 : -1))
        ..drawPath(
          path,
          Paint()
            ..color = dark
                ? Colors.white.withValues(alpha: 0.8)
                : const Color(0xFF7FA3C7).withValues(alpha: 0.8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..strokeCap = StrokeCap.round,
        )
        ..restore();
    }
  }

  /// 6 saniyede bir çatallı şimşek. Parlama düşük ve yavaş söner: ışığa
  /// duyarlı kullanıcılar için saniyede üçten az, yumuşak yanıp sönme.
  void _paintFlash(Canvas canvas, Size size, double t) {
    const period = 6.0;
    final p = t % period;
    if (p > 0.9) return;
    final glow = math.exp(-p * 5);
    final n = t ~/ period;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = Colors.white.withValues(alpha: (dark ? 0.14 : 0.22) * glow),
    );

    final rnd = math.Random(n * 97 + 11);
    var at = Offset(size.width * (0.15 + 0.7 * rnd.nextDouble()), -10);
    final bolt = Path()..moveTo(at.dx, at.dy);
    final end = size.height * (0.42 + 0.2 * rnd.nextDouble());
    while (at.dy < end) {
      at += Offset((rnd.nextDouble() - 0.5) * 52, 16 + rnd.nextDouble() * 26);
      bolt.lineTo(at.dx, at.dy);
      if (rnd.nextDouble() < 0.28) {
        // Yan kol.
        var b = at;
        final side = rnd.nextBool() ? 1 : -1;
        for (var k = 0; k < 4; k++) {
          b += Offset(
            side * (8 + rnd.nextDouble() * 16),
            10 + rnd.nextDouble() * 14,
          );
          bolt.lineTo(b.dx, b.dy);
        }
        bolt.moveTo(at.dx, at.dy);
      }
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(
        bolt,
        stroke
          ..color = const Color(0xFF8C7BFF).withValues(alpha: 0.55 * glow)
          ..strokeWidth = 9
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      )
      ..drawPath(
        bolt,
        stroke
          ..color = (dark ? Colors.white : const Color(0xFF6A5AE0)).withValues(
            alpha: glow,
          )
          ..strokeWidth = 2
          ..maskFilter = null,
      );
  }

  @override
  bool shouldRepaint(_EffectsPainter old) =>
      old.fx != fx || old.dark != dark || old.time != time;
}
