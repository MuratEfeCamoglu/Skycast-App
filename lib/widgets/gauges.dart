import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../theme/app_theme.dart';

const _startAngle = math.pi * 3 / 4; // sol alt
const _sweep = math.pi * 3 / 2; // 270°

/// 270°'lik yay gösterge; ortada değer metni. [fraction] 0…1 dışına taşarsa kırpılır.
class ArcGauge extends StatelessWidget {
  const ArcGauge({
    super.key,
    required this.fraction,
    required this.color,
    required this.value,
    this.unit = '',
  });

  final double fraction;
  final Color color;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96,
      child: CustomPaint(
        painter: _ArcPainter(fraction.clamp(0.0, 1.0), color),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(value, style: AppText.metricValue),
              if (unit.isNotEmpty) Text(unit, style: AppText.caption),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.fraction, this.color);

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) / 2 - 5;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      _startAngle,
      _sweep,
      false,
      stroke..color = AppColors.background,
    );
    canvas.drawArc(
      rect,
      _startAngle,
      _sweep * fraction,
      false,
      stroke..color = color,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.fraction != fraction || old.color != color;
}

/// Rüzgar pusulası: ok rüzgarın estiği yönü gösterir (geldiği yönün tersi).
class WindCompass extends StatelessWidget {
  const WindCompass({super.key, required this.deg, required this.kmh});

  final int deg;
  final double kmh;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96,
      child: CustomPaint(
        painter: _CompassPainter(deg),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${kmh.round()}', style: AppText.metricValue),
              Text('km/sa', style: AppText.caption),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  _CompassPainter(this.deg);

  final int deg;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 - 2;
    canvas.drawCircle(
      c,
      r - 10,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.border,
    );
    // Kuzey 0°, saat yönünde. Ekranda 0 rad = doğu olduğundan -90°.
    Offset at(double bearing, double radius) {
      final a = (bearing - 90) * math.pi / 180;
      return c + Offset(math.cos(a), math.sin(a)) * radius;
    }

    for (final (b, l) in [
      (0.0, 'K'),
      (90.0, 'D'),
      (180.0, 'G'),
      (270.0, 'B'),
    ]) {
      final tp = TextPainter(
        text: TextSpan(
          text: l,
          style: AppText.caption.copyWith(fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at(b, r - 1) - tp.size.center(Offset.zero));
    }

    // Halka üstünde: geldiği yönde nokta, estiği yönde ok ucu.
    // Gövde çizilmez; ortadaki yazıyla çakışırdı.
    final to = deg + 180.0;
    final paint = Paint()..color = AppColors.primary;
    canvas.drawCircle(at(deg.toDouble(), r - 10), 3.5, paint);
    final tip = at(to, r - 6);
    final left = at(to - 18, r - 20), right = at(to + 18, r - 20);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(left.dx, left.dy)
        ..lineTo(right.dx, right.dy)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_CompassPainter old) => old.deg != deg;
}

/// Gün doğumu → gün batımı yayı; güneş, şehrin şu anki saatine göre yay üzerinde.
class SunArc extends StatelessWidget {
  const SunArc({
    super.key,
    required this.sunrise,
    required this.sunset,
    required this.timezoneOffset,
    this.now,
  });

  /// UTC anlar.
  final DateTime sunrise;
  final DateTime sunset;
  final Duration timezoneOffset;

  /// Testler için; verilmezse şimdiki an.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final length = sunset.difference(sunrise);
    final elapsed = (now ?? DateTime.now().toUtc()).difference(sunrise);
    final fraction = length.inSeconds <= 0
        ? 0.0
        : elapsed.inSeconds / length.inSeconds;
    String local(DateTime t) => Fmt.hourMinute(t.add(timezoneOffset));
    final status = fraction < 0
        ? 'Güneş henüz doğmadı'
        : fraction > 1
        ? 'Güneş battı'
        : 'Gün batımına ${Fmt.duration(sunset.difference(now ?? DateTime.now().toUtc()))}';

    return Column(
      children: [
        SizedBox(
          height: 90,
          width: double.infinity,
          child: CustomPaint(painter: _SunPainter(fraction)),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _SunTime(label: 'Gün doğumu', time: local(sunrise)),
            Expanded(
              child: Text(
                '$status\nGün uzunluğu ${Fmt.duration(length)}',
                textAlign: TextAlign.center,
                style: AppText.caption,
              ),
            ),
            _SunTime(label: 'Gün batımı', time: local(sunset), end: true),
          ],
        ),
      ],
    );
  }
}

class _SunTime extends StatelessWidget {
  const _SunTime({required this.label, required this.time, this.end = false});

  final String label;
  final String time;
  final bool end;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    children: [
      Text(label, style: AppText.caption),
      Text(
        time,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    ],
  );
}

class _SunPainter extends CustomPainter {
  _SunPainter(this.fraction);

  /// 0 = gün doğumu, 1 = gün batımı; dışı gece.
  final double fraction;

  static const _sun = Color(0xFFFF9500);

  @override
  void paint(Canvas canvas, Size size) {
    // Yarım daire, ufuk alt kenarda.
    final r = math.min(size.width / 2 - 12, size.height - 12);
    final c = Offset(size.width / 2, size.height - 2);
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawLine(
      Offset(0, c.dy),
      Offset(size.width, c.dy),
      Paint()
        ..color = AppColors.border
        ..strokeWidth = 1,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      stroke..color = AppColors.background,
    );
    final f = fraction.clamp(0.0, 1.0);
    canvas.drawArc(rect, math.pi, math.pi * f, false, stroke..color = _sun);
    if (fraction >= 0 && fraction <= 1) {
      final a = math.pi + math.pi * f;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      canvas.drawCircle(p, 10, Paint()..color = _sun.withValues(alpha: 0.25));
      canvas.drawCircle(p, 6, Paint()..color = _sun);
    }
  }

  @override
  bool shouldRepaint(_SunPainter old) => old.fraction != fraction;
}
