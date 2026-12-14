import 'package:flutter/material.dart';

import '../core/weather_condition.dart';
import '../models/weather_models.dart';
import '../services/place_photo_service.dart';

/// Konumun fotoğrafı + hava durumuna göre renk katmanı. Fotoğraf yoksa yalnız gradyan.
///
/// Fotoğraf ili gösterir, renk katmanı atmosferi: yağmurda koyu mavi, gecede lacivert…
class PlaceBackdrop extends StatefulWidget {
  const PlaceBackdrop({
    super.key,
    required this.place,
    required this.condition,
    required this.isNight,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.showCredit = true,
    this.kenBurns = true,
  });

  final GeoPlace place;
  final WeatherCondition condition;
  final bool isNight;
  final Widget child;
  final BorderRadius borderRadius;

  /// Lisans gereği atıf satırı (Bugün hero'sunda açık).
  final bool showCredit;

  /// Hafif yakınlaşma (1.0 → 1.06, 20 sn). Hareket azaltma açıksa yapılmaz.
  final bool kenBurns;

  @override
  State<PlaceBackdrop> createState() => _PlaceBackdropState();
}

class _PlaceBackdropState extends State<PlaceBackdrop> {
  PlacePhoto? _photo;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(PlaceBackdrop old) {
    super.didUpdateWidget(old);
    if (old.place.id != widget.place.id ||
        old.place.name != widget.place.name) {
      _resolve();
    }
  }

  void _resolve() {
    final service = PlacePhotoService.instance;
    final place = widget.place;
    _photo = service.localPhoto(place);
    if (_photo != null) return;
    service.onlinePhoto(place).then((photo) {
      if (mounted && widget.place.id == place.id) {
        setState(() => _photo = photo);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.condition.gradient(isNight: widget.isNight);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final photo = _photo;

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: colors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: Duration(milliseconds: reduceMotion ? 0 : 400),
              // Varsayılan yerleşim gevşek boyut verir; fotoğraf tüm alanı kaplamalı.
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: photo == null
                  ? const SizedBox.expand()
                  : _Photo(
                      key: ValueKey(photo.image),
                      image: photo.image,
                      zoom: widget.kenBurns && !reduceMotion,
                    ),
            ),
          ),
          // Hava durumu rengi + metnin okunması için alttan koyulaşma.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colors.first.withValues(alpha: photo == null ? 0 : 0.55),
                    colors.last.withValues(alpha: photo == null ? 0 : 0.35),
                    Colors.black.withValues(alpha: photo == null ? 0 : 0.45),
                  ],
                ),
              ),
            ),
          ),
          widget.child,
          if (widget.showCredit && photo != null && photo.credit.isNotEmpty)
            Positioned(
              right: 12,
              bottom: 6,
              left: 12,
              child: Text(
                photo.credit,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({super.key, required this.image, required this.zoom});

  final ImageProvider image;
  final bool zoom;

  @override
  Widget build(BuildContext context) {
    final img = Image(
      image: image,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      // Yüklenemezse altta gradyan görünür.
      errorBuilder: (_, _, _) => const SizedBox.expand(),
    );
    if (!zoom) return img;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.0, end: 1.06),
      duration: const Duration(seconds: 20),
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: img,
    );
  }
}
