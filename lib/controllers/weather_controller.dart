import 'package:flutter/foundation.dart';

import '../core/weather_exception.dart';
import '../models/weather_models.dart';
import '../services/location_store.dart';
import '../services/weather_service.dart';

/// Uygulama durumu: seçili şehrin verisi, yükleme/hata durumu ve kayıtlı konumlar.
/// Ekranlar yalnızca okur; değişiklikler bu sınıfın metotlarıyla yapılır.
class WeatherController extends ChangeNotifier {
  WeatherController({WeatherService? service, LocationStore? store})
    : _service = service ?? WeatherService(),
      _store = store ?? LocationStore();

  final WeatherService _service;
  final LocationStore _store;

  WeatherData _data = buildMockWeather();
  GeoPlace _place = istanbul;
  bool _isLoading = false;
  String? _error;
  List<SavedLocation> _saved = const [];

  /// En son istenen yüklemenin numarası; geç gelen eski yanıtlar atılır.
  int _requestId = 0;

  WeatherData get data => _data;

  /// Gösterilen verinin konumu (il fotoğrafı ve harita için).
  GeoPlace get place => _place;
  bool get isLoading => _isLoading;
  String? get error => _error;
  List<SavedLocation> get savedLocations => List.unmodifiable(_saved);

  Future<void> init() async {
    _saved =
        await _store.load() ??
        [for (final p in defaultSavedPlaces) SavedLocation(place: p)];
    notifyListeners();
    await Future.wait([load(istanbul), refreshSaved()]);
  }

  Future<void> load(GeoPlace place) async {
    final id = ++_requestId;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _service.fetchWeather(place);
      if (id != _requestId) return;
      _data = data;
      _place = place;
      _updateSaved(place, data);
    } catch (e) {
      if (id != _requestId) return;
      _error = _message(e);
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Şehri arar ve listeye ekler. Başarılıysa null, değilse kullanıcıya gösterilecek mesaj.
  /// Bulunamayan şehir listeye eklenmez.
  Future<String?> addCity(String query) async {
    final q = query.trim();
    if (q.isEmpty) return 'Lütfen bir şehir adı girin.';
    try {
      final place = (await _service.searchPlaces(q)).first;
      final duplicate = _saved.any(
        (l) =>
            l.place.id == place.id ||
            l.city.toLowerCase() == place.name.toLowerCase(),
      );
      if (duplicate) return '"${place.name}" zaten listenizde.';
      final weather = await _service.fetchWeather(place);
      _saved = [..._saved, SavedLocation(place: place).withWeather(weather)];
      notifyListeners();
      await _store.save(_saved);
      return null;
    } catch (e) {
      return _message(e);
    }
  }

  Future<void> remove(SavedLocation location) async {
    _saved = _saved.where((l) => l.place.id != location.place.id).toList();
    notifyListeners();
    await _store.save(_saved);
  }

  /// Kayıtlı konumların sıcaklığını toplu yeniler; başarısız olanlar eski değerini korur.
  Future<void> refreshSaved() async {
    if (!_service.hasApiKey || _saved.isEmpty) return;
    final updated = await Future.wait(
      _saved.map((l) async {
        try {
          return l.withWeather(await _service.fetchWeather(l.place));
        } catch (_) {
          return l;
        }
      }),
    );
    // Yenileme sürerken liste değiştiyse (ekleme/silme) güncel listeye uygula.
    final byId = {for (final l in updated) l.place.id: l};
    _saved = [for (final l in _saved) byId[l.place.id] ?? l];
    notifyListeners();
    await _store.save(_saved);
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void _updateSaved(GeoPlace place, WeatherData data) {
    final i = _saved.indexWhere((l) => l.place.id == place.id);
    if (i < 0) return;
    _saved = [..._saved]..[i] = _saved[i].withWeather(data);
    _store.save(_saved);
  }

  String _message(Object e) => e is WeatherException
      ? e.message
      : '⚠️ Veri alınamadı. Lütfen tekrar deneyin.';
}
