import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/weather_condition.dart';
import 'app_theme.dart';

/// Seçili ilin havası; uygulama zemini ve tam ekran efektler buna göre değişir.
///
/// shortcut: [AppColors.palette] gibi tek global durum. `MainShell` yazar,
/// `MaterialApp.builder` içindeki efekt katmanı ve zemin okur.
class Ambience {
  const Ambience(this.condition, {this.isNight = false});

  final WeatherCondition condition;
  final bool isNight;

  /// Yüklenirken/veri yokken null: efekt yok, zemin nötr.
  static final current = ValueNotifier<Ambience?>(null);

  /// Zemin renk tonu.
  Color get tint => switch (condition) {
    WeatherCondition.clear =>
      isNight ? const Color(0xFF3F51B5) : const Color(0xFFFFB340),
    WeatherCondition.partlyCloudy =>
      isNight ? const Color(0xFF5C6BC0) : const Color(0xFF5AC8FA),
    WeatherCondition.cloudy => const Color(0xFF8E9AAF),
    WeatherCondition.rain => const Color(0xFF3B6FB6),
    WeatherCondition.storm => const Color(0xFF5E4BA8),
    WeatherCondition.snow => const Color(0xFF9FD8F5),
    WeatherCondition.fog => const Color(0xFFA0A4AB),
  };

  @override
  bool operator ==(Object other) =>
      other is Ambience &&
      other.condition == condition &&
      other.isNight == isNight;

  @override
  int get hashCode => Object.hash(condition, isNight);
}

/// Kartların üstünde biriken karın kalınlığı (0–1). Efekt katmanı kar
/// yağarken yavaşça artırır, hava değişince eritir.
abstract final class SnowCover {
  static final depth = ValueNotifier<double>(0);
}

/// [base] dekorasyonunu çizer; kar varken üst kenarına kar birikintisi ekler.
///
/// Kalınlık [SnowCover.depth]'ten okunur ve değiştikçe yalnızca boyama
/// yenilenir (yeniden kurulum yok).
class SnowCapDecoration extends Decoration {
  const SnowCapDecoration({this.base, this.radius = AppRadius.lg});

  final BoxDecoration? base;

  /// Kartın köşe yarıçapı; kar köşelerden içeride başlar.
  final double radius;

  @override
  EdgeInsetsGeometry get padding => base?.padding ?? EdgeInsets.zero;

  @override
  bool get isComplex => base?.isComplex ?? false;

  @override
  Path getClipPath(Rect rect, TextDirection textDirection) =>
      base?.getClipPath(rect, textDirection) ?? (Path()..addRect(rect));

  @override
  bool hitTest(Size size, Offset position, {TextDirection? textDirection}) =>
      base?.hitTest(size, position, textDirection: textDirection) ?? true;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _SnowCapPainter(this, onChanged);

  @override
  bool operator ==(Object other) =>
      other is SnowCapDecoration &&
      other.base == base &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(base, radius);
}

class _SnowCapPainter extends BoxPainter {
  _SnowCapPainter(this._decoration, VoidCallback? onChanged)
    : _base = _decoration.base?.createBoxPainter(onChanged),
      _listener = onChanged,
      super(onChanged) {
    if (_listener != null) SnowCover.depth.addListener(_listener);
  }

  final SnowCapDecoration _decoration;
  final BoxPainter? _base;
  final VoidCallback? _listener;

  /// En kalın kar, kart kenarının üstünde (px).
  static const _maxHeight = 7.0;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    _base?.paint(canvas, offset, configuration);
    final depth = SnowCover.depth.value;
    final size = configuration.size;
    if (depth < 0.02 || size == null || size.width < 60) return;

    final rect = offset & size;
    final h = _maxHeight * depth;
    final inset = math.min(_decoration.radius * 0.45, size.width / 4);
    final left = rect.left + inset;
    final right = rect.right - inset;
    final top = rect.top;

    // Kenara oturan, tümsekli kar şeridi. Tümsekler kart genişliğinden
    // türetilir: her kartta farklı ama karede sabit.
    final n = math.max(3, ((right - left) / 34).round());
    final seg = (right - left) / n;
    final path = Path()..moveTo(left - 2, top + 2.5);
    path.quadraticBezierTo(
      left,
      top - h * 0.3,
      left + seg * 0.2,
      top - h * 0.6,
    );
    for (var i = 0; i < n; i++) {
      final x0 = left + seg * i;
      final bump = 0.75 + 0.25 * math.sin(i * 2.3 + size.width * 0.07);
      final peak = h * bump;
      final endY = i == n - 1 ? top - h * 0.3 : top - h * 0.55;
      path.cubicTo(
        x0 + seg * 0.35,
        top - peak * 1.25,
        x0 + seg * 0.7,
        top - peak * 1.2,
        x0 + seg,
        endY,
      );
    }
    path
      ..quadraticBezierTo(right + 1, top - h * 0.1, right + 2, top + 2.5)
      // Kenarın biraz altına sarkar: kart ile kar arasında boşluk kalmaz.
      ..quadraticBezierTo(
        (left + right) / 2,
        top + 4 + h * 0.15,
        left - 2,
        top + 2.5,
      )
      ..close();

    final dark = AppColors.palette == AppPalette.dark;
    canvas.drawPath(
      path.shift(const Offset(0, 1.5)),
      Paint()
        ..color = dark
            ? Colors.black.withValues(alpha: 0.35)
            : const Color(0xFF7D93AD).withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Colors.white, Color(0xFFE6F0FA)],
        ).createShader(Rect.fromLTRB(left, top - h * 1.3, right, top + 4)),
    );
  }

  @override
  void dispose() {
    if (_listener != null) SnowCover.depth.removeListener(_listener);
    _base?.dispose();
    super.dispose();
  }
}
