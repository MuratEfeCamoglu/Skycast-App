import 'package:flutter/foundation.dart';

import '../core/weather_exception.dart';
import '../data/districts.dart';
import '../data/provinces.dart';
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
  bool _hasLiveData = false;
  String? _error;
  List<SavedLocation> _saved = const [];

  /// En son istenen yüklemenin numarası; geç gelen eski yanıtlar atılır.
  int _requestId = 0;

  WeatherData get data => _data;

  /// Gösterilen verinin konumu (il fotoğrafı ve harita için).
  GeoPlace get place => _place;
  bool get isLoading => _isLoading;

  /// İlk gerçek veri gelene kadar örnek veri yerine iskelet gösterilir.
  bool get showSkeleton => _isLoading && !_hasLiveData;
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
      _hasLiveData = true;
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
  /// Gösterilen konumu yeniden yükler (pull-to-refresh).
  Future<void> refresh() => load(_place);

  Future<String?> addCity(String query) async {
    final q = query.trim();
    if (q.isEmpty) return 'Lütfen bir şehir adı girin.';
    try {
      return await addPlace((await _service.searchPlaces(q)).first);
    } catch (e) {
      return _message(e);
    }
  }

  /// Arama önerileri (geocoding). Bulunamazsa boş liste; ağ hatası fırlatılır.
  Future<List<GeoPlace>> suggest(String query) async {
    try {
      return await _service.searchPlaces(query.trim());
    } on CityNotFoundException {
      return const [];
    }
  }

  /// Seçilen konumu listeye ekler. Başarılıysa null, değilse kullanıcı mesajı.
  Future<String?> addPlace(GeoPlace place) async {
    final duplicate = _saved.any(
      (l) =>
          l.place.id == place.id ||
          l.city.toLowerCase() == place.name.toLowerCase(),
    );
    if (duplicate) return '"${place.name}" zaten listenizde.';
    try {
      final weather = await _service.fetchWeather(place);
      _saved = [..._saved, SavedLocation(place: place).withWeather(weather)];
      notifyListeners();
      await _store.save(_saved);
      return null;
    } catch (e) {
      return _message(e);
    }
  }

  /// Sürükle-sırala: [newIndex], öğe çıkarıldıktan sonraki listedeki yeri.
  Future<void> reorder(int oldIndex, int newIndex) async {
    final list = [..._saved];
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    _saved = list;
    notifyListeners();
    await _store.save(_saved);
  }

  Future<void> remove(SavedLocation location) async {
    _saved = _saved.where((l) => l.place.id != location.place.id).toList();
    notifyListeners();
    await _store.save(_saved);
  }

  /// Kayıtlı konumların sıcaklığını toplu yeniler; başarısız olanlar eski değerini korur.
  Future<void> refreshSaved() async {
    if (_saved.isEmpty) return;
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

  /// Bir ilin ilçeleri ve anlık hava durumları (tek Open-Meteo isteği).
  /// 10 dakika saklanır; aynı anda gelen çağrılar (harita + liste) aynı isteği
  /// paylaşır. Ağ hatasında ilçeler hava durumsuz döner ve saklanmaz.
  Future<List<DistrictWeather>> districtWeather(Province province) {
    final cached = _districtCache[province.plate];
    if (cached != null &&
        DateTime.now().difference(cached.at) < const Duration(minutes: 10)) {
      return cached.items;
    }
    final items = _loadDistrictWeather(province);
    _districtCache[province.plate] = (at: DateTime.now(), items: items);
    items.then((list) {
      if (list.every((d) => d.weather == null)) {
        _districtCache.remove(province.plate);
      }
    });
    return items;
  }

  Future<List<DistrictWeather>> _loadDistrictWeather(Province province) async {
    final districts = (await DistrictData.load())[province.plate] ?? const [];
    List<CurrentBrief>? briefs;
    try {
      briefs = await _service.fetchCurrentMany([
        for (final d in districts) d.toPlace(),
      ]);
    } catch (_) {
      briefs = null;
    }
    return [
      for (final (i, d) in districts.indexed)
        DistrictWeather(d, briefs?.elementAtOrNull(i)),
    ];
  }

  final _districtCache =
      <int, ({DateTime at, Future<List<DistrictWeather>> items})>{};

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

/// İlçe ve (alınabildiyse) anlık hava durumu.
class DistrictWeather {
  const DistrictWeather(this.district, this.weather);

  final District district;
  final CurrentBrief? weather;
}
