import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
    this.gallery = false,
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

  /// Birden çok fotoğraf varsa kendiliğinden ve yana kaydırarak değişir.
  /// Kapalıyken yalnızca ilk fotoğraf gösterilir.
  final bool gallery;

  @override
  State<PlaceBackdrop> createState() => _PlaceBackdropState();
}

class _PlaceBackdropState extends State<PlaceBackdrop> {
  static const _interval = Duration(seconds: 8);

  List<PlacePhoto> _photos = const [];
  int _index = 0;
  Timer? _timer;
  bool _autoPlay = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Gizli sekmede ve "hareketi azalt" açıkken kendiliğinden değişmez.
    _autoPlay =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    _schedule();
  }

  @override
  void didUpdateWidget(PlaceBackdrop old) {
    super.didUpdateWidget(old);
    if (old.place.id != widget.place.id ||
        old.place.name != widget.place.name) {
      _resolve();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _resolve() {
    final service = PlacePhotoService.instance;
    final place = widget.place;
    bool stillCurrent() =>
        mounted &&
        widget.place.id == place.id &&
        widget.place.name == place.name;
    void show(List<PlacePhoto> photos) {
      if (!stillCurrent() || photos.isEmpty) return;
      setState(() {
        _photos = widget.gallery ? photos : photos.take(1).toList();
        _index = 0;
      });
      _schedule();
    }

    final local = service.localPhoto(place);
    _photos = [?local];
    _index = 0;
    _schedule();
    if (local != null) {
      // İlçe fotoğrafları gelince il fotoğrafının yerine geçer.
      service.gallery(place).then(show);
    } else {
      service.onlinePhoto(place).then((photo) => show([?photo]));
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (_autoPlay && _photos.length > 1) {
      _timer = Timer(_interval, () => _step(1));
    }
  }

  /// Sıradaki fotoğraf önce indirilir, sonra gösterilir; açılamayan atlanır.
  Future<void> _step(int by) async {
    _timer?.cancel();
    final photos = _photos;
    if (photos.length < 2) return;
    final next = (_index + by) % photos.length;
    var failed = false;
    await precacheImage(
      photos[next].image,
      context,
      onError: (_, _) => failed = true,
    );
    if (!mounted || !identical(photos, _photos)) return;
    setState(() {
      if (failed) {
        final current = photos[_index];
        _photos = [...photos]..removeAt(next);
        _index = _photos.indexOf(current);
      } else {
        _index = next;
      }
    });
    _schedule();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.condition.gradient(isNight: widget.isNight);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final photo = _photos.isEmpty ? null : _photos[_index];
    final many = _photos.length > 1;

    final card = ClipRRect(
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
              duration: Duration(milliseconds: reduceMotion ? 0 : 700),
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
          if (many)
            Positioned(
              top: 9,
              left: 0,
              right: 0,
              child: _Dots(count: _photos.length, index: _index),
            ),
          if (photo != null &&
              (photo.caption != null ||
                  (widget.showCredit && photo.credit.isNotEmpty)))
            Positioned(
              right: 12,
              bottom: 6,
              left: 12,
              child: Row(
                children: [
                  if (photo.caption case final caption?)
                    _Caption(caption, key: ValueKey(caption)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.showCredit ? photo.credit : '',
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
            ),
        ],
      ),
    );
    if (!many) return card;
    return Semantics(
      container: true,
      label: 'Fotoğraf ${_index + 1} / ${_photos.length}',
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v.abs() > 80) _step(v < 0 ? 1 : -1);
        },
        child: card,
      ),
    );
  }
}

/// Kaçıncı fotoğrafta olunduğunu gösteren noktalar.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: i == index ? 16 : 5,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: i == index ? 0.95 : 0.45),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}

/// Görseldeki yerin adı: alt satırda, atfın solunda küçük etiket.
class _Caption extends StatelessWidget {
  const _Caption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Görsel: $text',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.32),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.mapPin, size: 10, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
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
