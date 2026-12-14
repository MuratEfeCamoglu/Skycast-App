import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;

import '../data/province_photo_credits.dart';
import '../data/provinces.dart';
import '../models/weather_models.dart';

/// Arka plan fotoğrafı ve lisansın istediği atıf satırı.
class PlacePhoto {
  const PlacePhoto(this.image, this.credit);

  final ImageProvider image;
  final String credit;
}

/// Bir konumun fotoğrafını bulur:
/// 1. Türkiye ili → uygulamaya gömülü fotoğraf (çevrimdışı çalışır).
/// 2. Diğerleri → Vikipedi özetindeki ana görsel (tr, yoksa en), önbellekli.
/// 3. İkisi de yoksa null: çağıran hava durumu gradyanını gösterir.
class PlacePhotoService {
  PlacePhotoService({http.Client? client}) : _client = client ?? http.Client();

  static PlacePhotoService instance = PlacePhotoService();

  final http.Client _client;
  final Map<String, Future<PlacePhoto?>> _cache = {};

  /// Gömülü il fotoğrafı; anında döner. Türkiye ili değilse null.
  PlacePhoto? localPhoto(GeoPlace place) {
    final province = provinceFor(place);
    if (province == null) return null;
    return PlacePhoto(
      AssetImage(province.assetPath),
      provincePhotoCredits[province.plate] ?? '',
    );
  }

  /// Gömülü fotoğrafı olmayan yerler için Vikipedi görseli (yer adına göre önbellekli).
  Future<PlacePhoto?> onlinePhoto(GeoPlace place) =>
      _cache.putIfAbsent(place.name, () => _fromWikipedia(place.name));

  Future<PlacePhoto?> _fromWikipedia(String title) async {
    for (final lang in const ['tr', 'en']) {
      try {
        final res = await _client
            .get(
              Uri.https(
                '$lang.wikipedia.org',
                '/api/rest_v1/page/summary/${Uri.encodeComponent(title)}',
              ),
            )
            .timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) continue;
        final json =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        if (json['type'] == 'disambiguation') continue;
        final url =
            ((json['thumbnail'] ?? json['originalimage'])
                    as Map<String, dynamic>?)?['source']
                as String?;
        if (url == null || !_looksLikePhoto(url)) continue;
        return PlacePhoto(
          CachedNetworkImageProvider(url),
          'Görsel: Vikipedi ($lang) · Wikimedia Commons',
        );
      } catch (_) {
        // Ağ yoksa veya yanıt bozuksa sıradaki dile geç; sonunda gradyan kalır.
      }
    }
    return null;
  }

  /// Vikipedi bazen harita, bayrak ya da arma döndürür; onları fotoğraf saymayız.
  static bool _looksLikePhoto(String url) {
    final file = Uri.decodeComponent(url.split('/').last).toLowerCase();
    if (file.contains('.svg')) return false;
    return !RegExp(
      r'map|harita|location|locator|flag|bayra|coat|arma|logo|seal',
    ).hasMatch(file);
  }
}
