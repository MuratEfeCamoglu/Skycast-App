import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:http/http.dart' as http;

import '../data/district_highlights.dart';
import '../data/province_photo_credits.dart';
import '../data/provinces.dart';
import '../models/weather_models.dart';

/// Arka plan fotoğrafı ve lisansın istediği atıf satırı.
class PlacePhoto {
  const PlacePhoto(this.image, this.credit, {this.caption});

  final ImageProvider image;
  final String credit;

  /// Görseldeki yerin adı (ör. "Güvercinada Kalesi"); il fotoğrafında yok.
  final String? caption;
}

/// Bir konumun fotoğrafını bulur:
/// 0. İlçe → [gallery]: hazır dizindeki meydan, manzara ve simge yer
///    fotoğrafları; dizinde yoksa ilçe maddesinin görseli ([landmarkFor]).
///    Yüklenene ya da bulunamazsa il fotoğrafı kalır.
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

  /// `tool/build_district_photos.py` ile üretilen dizin:
  /// plaka → ilçe → `[dosya, atıf, etiket?]` listesi.
  static const indexPath = 'assets/district_photos.json';
  Future<Map<String, dynamic>>? _index;

  Future<Map<String, dynamic>> _loadIndex() async {
    try {
      return jsonDecode(await rootBundle.loadString(indexPath))
          as Map<String, dynamic>;
    } catch (_) {
      return const {};
    }
  }

  /// İl ya da ilçenin fotoğrafları, en temsili olan önce. İl merkezinde ilk
  /// sırada gömülü il fotoğrafı vardır. Türkiye dışında boş.
  Future<List<PlacePhoto>> gallery(GeoPlace place) async {
    final province = provinceFor(place);
    if (province == null) return const [];
    final name = normalizeTr(place.name);
    final districts =
        (await (_index ??= _loadIndex()))['${province.plate}'] as Map? ??
        const {};
    final photos = <PlacePhoto>[
      if (name == normalizeTr(province.name)) ?localPhoto(place),
      for (final e in districts.entries)
        if (normalizeTr(e.key as String) == name)
          for (final p in (e.value as List).cast<List<dynamic>>())
            PlacePhoto(
              CachedNetworkImageProvider(_commonsUrl(p[0] as String)),
              '${p[1]} · Wikimedia Commons',
              caption: p.length > 2 ? p[2] as String : e.key as String,
            ),
    ];
    if (photos.isNotEmpty) return photos;
    final landmark = await landmarkPhoto(place);
    return [?landmark];
  }

  static String _commonsUrl(String file) => Uri.https(
    'commons.wikimedia.org',
    '/wiki/Special:FilePath/$file',
    {'width': '1280'},
  ).toString();

  /// İlçenin simge yerinin görseli; tanımlı değilse ya da alınamazsa null.
  Future<PlacePhoto?> landmarkPhoto(GeoPlace place) {
    final landmark = landmarkFor(place);
    if (landmark == null) return Future.value();
    return _cache.putIfAbsent(
      'landmark:${landmark.lang}:${landmark.article}',
      () => _pageImage(landmark),
    );
  }

  /// Vikipedi maddesinin ana görseli, ekran için 1280 px genişlikte.
  ///
  /// İlçe maddelerinin ana görseli çoğu zaman konum haritasıdır; o zaman
  /// maddenin Wikidata kaydındaki görsel (P18) denenir.
  Future<PlacePhoto?> _pageImage(DistrictLandmark landmark) async {
    try {
      final json = await _getJson(
        Uri.https('${landmark.lang}.wikipedia.org', '/w/api.php', {
          'action': 'query',
          'prop': 'pageimages|pageprops',
          'piprop': 'thumbnail',
          'pithumbsize': '1280',
          'ppprop': 'wikibase_item',
          'redirects': '1',
          'format': 'json',
          'titles': landmark.article,
        }),
      );
      final pages =
          ((json?['query'] as Map<String, dynamic>?)?['pages'] as Map?)?.values;
      final page = pages?.firstOrNull as Map?;
      if (page == null || page.containsKey('missing')) return null;

      final url = (page['thumbnail'] as Map?)?['source'] as String?;
      if (url != null && _looksLikePhoto(url)) {
        return PlacePhoto(
          CachedNetworkImageProvider(url),
          'Görsel: Vikipedi (${landmark.lang}) · Wikimedia Commons',
          caption: landmark.title,
        );
      }

      final item = (page['pageprops'] as Map?)?['wikibase_item'] as String?;
      final file = item == null ? null : await _wikidataImage(item);
      if (file == null || !_looksLikePhoto(file)) return null;
      return PlacePhoto(
        CachedNetworkImageProvider(_commonsUrl(file)),
        'Görsel: Wikimedia Commons',
        caption: landmark.title,
      );
    } catch (_) {
      return null;
    }
  }

  /// Wikidata kaydının "görsel" (P18) dosya adı.
  Future<String?> _wikidataImage(String item) async {
    final json = await _getJson(
      Uri.https('www.wikidata.org', '/w/api.php', {
        'action': 'wbgetentities',
        'ids': item,
        'props': 'claims',
        'format': 'json',
      }),
    );
    final entity =
        ((json?['entities'] as Map<String, dynamic>?)?[item]) as Map?;
    final claims = ((entity?['claims'] as Map?)?['P18'] as List?) ?? const [];
    for (final c in claims) {
      final value =
          (((c as Map)['mainsnak'] as Map?)?['datavalue'] as Map?)?['value'];
      if (value is String) return value;
    }
    return null;
  }

  Future<Map<String, dynamic>?> _getJson(Uri uri) async {
    final res = await _client.get(uri).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return null;
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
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

  /// Vikipedi bazen harita, bayrak ya da arma döndürür; onları fotoğraf
  /// saymayız. [url] tam adres ya da yalnızca dosya adı olabilir.
  static bool _looksLikePhoto(String url) {
    final path = url.split('?').first;
    final file = Uri.decodeComponent(path.split('/').last).toLowerCase();
    if (file.contains('.svg')) return false;
    // "arma" tek başına aranmaz: Marmaris, Marmara gibi adlara takılır.
    return !RegExp(
      r'map|harita|location|locator|konum|districts|in_turkey|flag|bayra'
      r'|coat_of_arms|coat of arms|arması|amblem|logo|seal',
    ).hasMatch(file);
  }
}
