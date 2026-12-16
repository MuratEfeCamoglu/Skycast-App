import 'dart:math';

import 'package:flutter/material.dart';

import '../core/weather_condition.dart';

/// Elle çizilmiş, hareketli hava simgesi.
///
/// Güneş ışınları döner, bulutlar süzülür, yağmur/kar düşer, şimşek çakar,
/// sis kayar. Çok sayıda simge aynı anda çizilecekse (ilçe haritası) dışarıdan
/// tek bir [clock] verilir; verilmezse simge kendi saatini kurar.
/// "Hareketi azalt" açıksa ya da [animate] false ise durağan kare çizilir.
class AnimatedWeatherIcon extends StatefulWidget {
  const AnimatedWeatherIcon({
    super.key,
    required this.condition,
    this.isNight = false,
    this.size = 32,
    this.clock,
    this.animate = true,
    this.phase = 0,
  });

  final WeatherCondition condition;
  final bool isNight;
  final double size;

  /// 0→1 arası tekrar eden ortak saat (ör. 4 sn'lik `repeat()`).
  final Animation<double>? clock;
  final bool animate;

  /// Yan yana simgeler aynı anda kıpırdamasın diye 0–1 kaydırma.
  final double phase;

  /// Tam turun süresi; ortak saat kuranlar da bunu kullanır.
  static const period = Duration(seconds: 4);

  @override
  State<AnimatedWeatherIcon> createState() => _AnimatedWeatherIconState();
}

class _AnimatedWeatherIconState extends State<AnimatedWeatherIcon>
    with SingleTickerProviderStateMixin {
  AnimationController? _own;

  bool get _still =>
      !widget.animate || MediaQuery.of(context).disableAnimations;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AnimatedWeatherIcon old) {
    super.didUpdateWidget(old);
    _sync();
  }

  /// Dışarıdan saat yoksa ve hareket açıksa kendi saatini çalıştır.
  void _sync() {
    final needOwn = widget.clock == null && !_still;
    if (needOwn && _own == null) {
      _own = AnimationController(
        vsync: this,
        duration: AnimatedWeatherIcon.period,
      )..repeat();
    } else if (!needOwn && _own != null) {
      _own!.dispose();
      _own = null;
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock = _still ? null : (widget.clock ?? _own);
    return Semantics(
      label: widget.condition.label(isNight: widget.isNight),
      image: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: WeatherIconPainter(
              condition: widget.condition,
              isNight: widget.isNight,
              clock: clock,
              phase: widget.phase,
            ),
          ),
        ),
      ),
    );
  }
}

/// Simgeyi 1×1 birimlik kutuda çizer; [clock] null ise durağan kare.
class WeatherIconPainter extends CustomPainter {
  WeatherIconPainter({
    required this.condition,
    required this.isNight,
    required this.clock,
    this.phase = 0,
  }) : super(repaint: clock);

  final WeatherCondition condition;
  final bool isNight;
  final Animation<double>? clock;
  final double phase;

  static const _sun = Color(0xFFFFB020);
  static const _sunCore = Color(0xFFFFCC4D);
  static const _moon = Color(0xFF8C9EEA);
  static const _cloud = Color(0xFFDCE3EA);
  static const _cloudEdge = Color(0xFFAAB7C4);
  static const _cloudDark = Color(0xFF8E9BAA);
  static const _stormCloud = Color(0xFF6B7686);
  static const _drop = Color(0xFF2F80ED);
  static const _flake = Color(0xFF4FA8E8);
  static const _bolt = Color(0xFFFFC21A);
  static const _fog = Color(0xFF9AA6B2);

  @override
  void paint(Canvas canvas, Size size) {
    // t: 0→1 döngü; durağan karede hareketin "güzel" anı.
    final t = clock == null ? 0.3 : (clock!.value + phase) % 1.0;
    canvas.save();
    canvas.scale(size.width, size.height);
    switch (condition) {
      case WeatherCondition.clear:
        isNight
            ? _drawMoon(canvas, t, const Offset(.5, .5), .3)
            : _drawSun(canvas, t, const Offset(.5, .5), .2);
      case WeatherCondition.partlyCloudy:
        if (isNight) {
          _drawMoon(canvas, t, const Offset(.36, .36), .2);
        } else {
          _drawSun(canvas, t, const Offset(.36, .36), .14);
        }
        _drawCloud(
          canvas,
          Offset(.58 + .03 * sin(t * 2 * pi), .62),
          .62,
          _cloud,
          _cloudEdge,
        );
      case WeatherCondition.cloudy:
        _drawCloud(
          canvas,
          Offset(.38 - .03 * sin(t * 2 * pi), .42),
          .52,
          _cloudDark,
          _cloudDark,
        );
        _drawCloud(
          canvas,
          Offset(.56 + .03 * sin(t * 2 * pi), .6),
          .68,
          _cloud,
          _cloudEdge,
        );
      case WeatherCondition.rain:
        _drawFalling(canvas, t, (c, p, a) => _drawDrop(c, p, a));
        _drawCloud(
          canvas,
          Offset(.5 + .015 * sin(t * 2 * pi), .4),
          .74,
          _cloud,
          _cloudEdge,
        );
      case WeatherCondition.snow:
        _drawFalling(
          canvas,
          t,
          (c, p, a) => _drawFlake(c, p, a, t),
          sway: true,
        );
        _drawCloud(
          canvas,
          Offset(.5 + .015 * sin(t * 2 * pi), .4),
          .74,
          _cloud,
          _cloudEdge,
        );
      case WeatherCondition.storm:
        _drawFalling(canvas, t, (c, p, a) => _drawDrop(c, p, a), count: 2);
        _drawCloud(
          canvas,
          const Offset(.5, .38),
          .76,
          _stormCloud,
          _stormCloud,
        );
        _drawBolt(canvas, t);
      case WeatherCondition.fog:
        _drawFog(canvas, t);
    }
    canvas.restore();
  }

  void _drawSun(Canvas canvas, double t, Offset c, double r) {
    final rays = Paint()
      ..color = _sun
      ..strokeWidth = r * .32
      ..strokeCap = StrokeCap.round;
    // Dönme yok: ışınlar ve gövde yavaşça nabız atar.
    final pulse = 1 + .05 * sin(t * 2 * pi);
    final reach = r * (1.85 + .15 * sin(t * 2 * pi));
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      final d = Offset(cos(a), sin(a));
      canvas.drawLine(c + d * (r * 1.45), c + d * reach, rays);
    }
    canvas.drawCircle(c, r * pulse, Paint()..color = _sun);
    canvas.drawCircle(c, r * .7 * pulse, Paint()..color = _sunCore);
  }

  void _drawMoon(Canvas canvas, double t, Offset c, double r) {
    final bob = Offset(0, .02 * sin(t * 2 * pi));
    final moon = Path()..addOval(Rect.fromCircle(center: c + bob, radius: r));
    final bite = Path()
      ..addOval(
        Rect.fromCircle(
          center: c + bob + Offset(r * .55, -r * .35),
          radius: r * .85,
        ),
      );
    canvas.drawPath(
      Path.combine(PathOperation.difference, moon, bite),
      Paint()..color = _moon,
    );
    // Göz kırpan yıldız
    final s = (.5 + .5 * sin(t * 2 * pi * 2)).clamp(0.0, 1.0);
    final star = Paint()..color = _moon.withValues(alpha: .35 + .65 * s);
    final p = c + Offset(r * 1.05, -r * .75);
    canvas.drawCircle(p, r * .1 * (.6 + .4 * s), star);
  }

  /// Taban yuvarlatılmış dikdörtgen + üstte iki tümsek; [w] genişlik.
  void _drawCloud(Canvas canvas, Offset c, double w, Color fill, Color edge) {
    final h = w * .36;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c + Offset(0, h * .25), width: w, height: h),
          Radius.circular(h / 2),
        ),
      )
      ..addOval(
        Rect.fromCircle(center: c + Offset(-w * .16, -h * .05), radius: w * .2),
      )
      ..addOval(
        Rect.fromCircle(center: c + Offset(w * .12, -h * .25), radius: w * .26),
      );
    // Önce kalın kontur, sonra dolgu: parçaların iç çizgileri dolguyla örtülür,
    // yalnızca birleşik bulutun dış hattı kalır.
    canvas.drawPath(
      path,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = .06
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(path, Paint()..color = fill);
  }

  /// Bulutun altından düşen damlalar/taneler; her biri farklı fazda.
  void _drawFalling(
    Canvas canvas,
    double t,
    void Function(Canvas, Offset, double) draw, {
    int count = 3,
    bool sway = false,
  }) {
    const xs = [.32, .5, .68];
    const offsets = [0.0, .45, .2];
    for (var i = 0; i < count; i++) {
      final x = count == 2 ? (i == 0 ? .36 : .64) : xs[i];
      final f = (t * (sway ? 1 : 2) + offsets[i]) % 1.0; // yağmur iki kat hızlı
      final y = .52 + f * .42;
      final alpha = f < .15 ? f / .15 : (f > .8 ? (1 - f) / .2 : 1.0);
      final dx = sway ? .04 * sin((f + i) * 2 * pi) : -.04 * f;
      draw(canvas, Offset(x + dx, y), alpha);
    }
  }

  void _drawDrop(Canvas canvas, Offset p, double alpha) {
    canvas.drawLine(
      p,
      p + const Offset(-.03, .1),
      Paint()
        ..color = _drop.withValues(alpha: alpha)
        ..strokeWidth = .055
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawFlake(Canvas canvas, Offset p, double alpha, double t) {
    final paint = Paint()
      ..color = _flake.withValues(alpha: alpha)
      ..strokeWidth = .03
      ..strokeCap = StrokeCap.round;
    final spin = t * pi;
    for (var i = 0; i < 3; i++) {
      final a = spin + i * pi / 3;
      final d = Offset(cos(a), sin(a)) * .045;
      canvas.drawLine(p - d, p + d, paint);
    }
  }

  void _drawBolt(Canvas canvas, double t) {
    // Döngüde iki hızlı çakış, arada karanlık.
    final flash = switch (t) {
      < .06 => 1.0,
      < .1 => .2,
      < .16 => 1.0,
      < .3 => 1 - (t - .16) / .14,
      _ => clock == null ? 1.0 : 0.0,
    };
    if (flash <= 0) return;
    final bolt = Path()
      ..moveTo(.54, .5)
      ..lineTo(.42, .72)
      ..lineTo(.51, .72)
      ..lineTo(.45, .92)
      ..lineTo(.62, .66)
      ..lineTo(.53, .66)
      ..lineTo(.6, .5)
      ..close();
    canvas.drawPath(bolt, Paint()..color = _bolt.withValues(alpha: flash));
  }

  void _drawFog(Canvas canvas, double t) {
    final paint = Paint()
      ..strokeWidth = .075
      ..strokeCap = StrokeCap.round;
    const ys = [.32, .5, .68];
    const widths = [.5, .64, .44];
    for (var i = 0; i < 3; i++) {
      final dx = .07 * sin(t * 2 * pi + i * 2.1);
      paint.color = _fog.withValues(alpha: 1 - i * .18);
      final half = widths[i] / 2;
      canvas.drawLine(
        Offset(.5 - half + dx, ys[i]),
        Offset(.5 + half + dx, ys[i]),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(WeatherIconPainter old) =>
      old.condition != condition ||
      old.isNight != isNight ||
      old.clock != clock ||
      old.phase != phase;
}
