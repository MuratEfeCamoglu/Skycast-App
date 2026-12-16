import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/weather_models.dart';
import '../theme/app_theme.dart';
import '../core/weather_condition.dart';
import '../widgets/city_app_bar.dart';
import '../widgets/place_backdrop.dart';

/// "Diğer şehirler nasıl?": öneri listeli arama, il görselli kayıtlı konum kartları.
/// Kartlar uzun basıp sürüklenerek sıralanır, sola kaydırılarak silinir.
class LocationsScreen extends StatefulWidget {
  final List<SavedLocation> savedLocations;
  final ValueChanged<SavedLocation> onSelectCity;
  final Future<void> Function(SavedLocation) onRemove;

  /// Aşağı çekince yeniden yükler.
  final Future<void> Function() onRefresh;
  final Future<List<GeoPlace>> Function(String) onSuggest;
  final void Function(int oldIndex, int newIndex) onReorder;

  /// Başarılıysa null, değilse hata mesajı döner.
  final Future<String?> Function(String) onAddCity;
  final Future<String?> Function(GeoPlace) onAddPlace;

  const LocationsScreen({
    super.key,
    required this.savedLocations,
    required this.onSelectCity,
    required this.onAddCity,
    required this.onAddPlace,
    required this.onSuggest,
    required this.onReorder,
    required this.onRemove,
    required this.onRefresh,
  });

  @override
  State<LocationsScreen> createState() => _LocationsScreenState();
}

class _LocationsScreenState extends State<LocationsScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<GeoPlace> _suggestions = const [];
  bool _isAdding = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String text) {
    _debounce?.cancel();
    final q = text.trim();
    if (q.length < 2) {
      setState(() => _suggestions = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      List<GeoPlace> result;
      try {
        result = await widget.onSuggest(q);
      } catch (_) {
        result =
            const []; // Ağ hatası: öneri yok, Enter ile ekleme hatayı gösterir.
      }
      // Yanıt gelene kadar metin değiştiyse eski sonucu gösterme.
      if (!mounted || _searchController.text.trim() != q) return;
      setState(() => _suggestions = result);
    });
  }

  Future<void> _add({GeoPlace? place}) async {
    final query = _searchController.text.trim();
    if (place == null && query.isEmpty) {
      _snack('Lütfen bir şehir adı girin.', Colors.orange);
      return;
    }
    _debounce?.cancel();
    setState(() => _isAdding = true);
    final error = place != null
        ? await widget.onAddPlace(place)
        : _suggestions.isNotEmpty
        ? await widget.onAddPlace(_suggestions.first)
        : await widget.onAddCity(query);
    final name = place?.name ?? _suggestions.firstOrNull?.name ?? query;
    if (!mounted) return;
    setState(() => _isAdding = false);
    if (error == null) {
      _searchController.clear();
      setState(() => _suggestions = const []);
      FocusScope.of(context).unfocus();
      _snack('"$name" konumlar listesine eklendi.', Colors.green.shade600);
    } else {
      _snack(error, Colors.redAccent);
    }
  }

  void _snack(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<bool> _confirmRemove(SavedLocation location) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        title: const Text(
          'Konumu Kaldır',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text('"${location.city}" listenizden kaldırılsın mı?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade400,
              foregroundColor: Colors.white,
            ),
            child: const Text('Kaldır'),
          ),
        ],
      ),
    );
    if (confirm == true) await widget.onRemove(location);
    return false; // Listeden controller kaldırır.
  }

  @override
  Widget build(BuildContext context) {
    final saved = widget.savedLocations;
    return Scaffold(
      appBar: const CityAppBar(title: 'Konumlar'),
      body: RefreshIndicator(
        onRefresh: widget.onRefresh,
        child: ReorderableListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          // Yüzen sekme çubuğu kadar boşluk (Scaffold.extendBody).
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _searchField(),
              if (_suggestions.isNotEmpty) _suggestionList(),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Kayıtlı Konumlar',
                      style: AppText.sectionTitle,
                    ),
                  ),
                  Text('${saved.length} konum', style: AppText.caption),
                ],
              ),
              if (saved.length > 1) ...[
                const SizedBox(height: 2),
                Text(
                  'Sıralamak için basılı tutup sürükleyin, silmek için sola kaydırın',
                  style: AppText.caption,
                ),
              ],
              const SizedBox(height: 12),
              if (saved.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: cardDecoration(),
                  child: Column(
                    children: [
                      Icon(LucideIcons.mapPin, size: 40, color: Colors.grey),
                      SizedBox(height: 12),
                      Text('Henüz konum eklenmedi', style: AppText.caption),
                    ],
                  ),
                ),
            ],
          ),
          itemCount: saved.length,
          onReorderItem: widget.onReorder,
          itemBuilder: (context, idx) {
            final loc = saved[idx];
            return Padding(
              key: ValueKey(loc.place.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: Dismissible(
                key: ValueKey('dismiss-${loc.place.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  decoration: BoxDecoration(
                    color: Colors.red.shade400,
                    borderRadius: AppRadius.lgAll,
                  ),
                  child: const Icon(
                    LucideIcons.trash2,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                confirmDismiss: (_) => _confirmRemove(loc),
                child: _LocationCard(
                  location: loc,
                  onTap: () => widget.onSelectCity(loc),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _searchField() {
    return Container(
      decoration: cardDecoration(),
      child: TextField(
        controller: _searchController,
        enabled: !_isAdding,
        textInputAction: TextInputAction.search,
        onChanged: _onQueryChanged,
        onSubmitted: (_) => _add(),
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          hintText: 'Şehir veya ilçe ara',
          hintStyle: TextStyle(color: AppColors.textSecondary),
          prefixIcon: Icon(
            LucideIcons.search,
            color: AppColors.textSecondary,
            size: 20,
          ),
          suffixIcon: _isAdding
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
      ),
    );
  }

  Widget _suggestionList() {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final (i, p) in _suggestions.indexed) ...[
              if (i > 0)
                Divider(height: 1, indent: 52, color: AppColors.border),
              ListTile(
                leading: Icon(
                  LucideIcons.mapPin,
                  size: 20,
                  color: AppColors.primary,
                ),
                title: Text(
                  p.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [p.state, p.country].where((s) => s.isNotEmpty).join(', '),
                  style: AppText.caption,
                ),
                trailing: Icon(
                  LucideIcons.plus,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                onTap: _isAdding ? null : () => _add(place: p),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kayıtlı konum kartı: il fotoğrafı üzerinde ad, durum ve sıcaklık.
class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.location, required this.onTap});

  final SavedLocation location;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final loc = location;
    const shadow = [Shadow(color: Colors.black38, blurRadius: 6)];
    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
      ),
      child: PlaceBackdrop(
        place: loc.place,
        condition: loc.condition ?? WeatherCondition.cloudy,
        isNight: loc.isNight,
        borderRadius: AppRadius.lgAll,
        kenBurns: false,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 16, 24),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            shadows: shadow,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (loc.condition case final c?) ...[
                              Icon(
                                c.icon(isNight: loc.isNight),
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Text(
                              loc.condition?.label(isNight: loc.isNight) ??
                                  'Güncellenmedi',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                shadows: shadow,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    loc.temp == null ? '—' : '${loc.temp}°',
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -1.5,
                      shadows: shadow,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    LucideIcons.chevronRight,
                    color: Colors.white70,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
