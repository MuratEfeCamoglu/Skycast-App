import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'controllers/settings_controller.dart';
import 'controllers/weather_controller.dart';
import 'models/weather_models.dart';
import 'screens/weatherscreen.dart';
import 'screens/forecast.dart';
import 'screens/locations.dart';
import 'screens/details.dart';
import 'theme/app_theme.dart';
import 'theme/weather_ambience.dart';
import 'widgets/floating_tab_bar.dart';
import 'widgets/skeleton.dart';
import 'widgets/weather_effects.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _settings = SettingsController();

  @override
  void initState() {
    super.initState();
    _settings.load();
  }

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
        title: 'Skycast Weather',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(AppPalette.light, Brightness.light),
        darkTheme: buildAppTheme(AppPalette.dark, Brightness.dark),
        // Kullanıcı seçimi (Ayarlar) ya da sistem; palet anında değişir
        // (MainShell yeniden kurar).
        themeMode: _settings.themeMode,
        themeAnimationDuration: Duration.zero,
        // Erişilebilirlik tercihleri tüm uygulamaya; hava efektleri her
        // şeyin (sayfalar, sekme çubuğu, sayfa kağıtları) üstünde.
        builder: (context, child) {
          // Palet burada, tüm sayfalardan (açılan Ayarlar dahil) önce seçilir.
          AppColors.palette = Theme.of(context).brightness == Brightness.dark
              ? AppPalette.dark
              : AppPalette.light;
          return SettingsScope(
            settings: _settings,
            child: MediaQuery(
              data: _settings.apply(MediaQuery.of(context)),
              child: Stack(
                children: [
                  child!,
                  Positioned.fill(
                    child: WeatherEffects(enabled: _settings.weatherEffects),
                  ),
                ],
              ),
            ),
          );
        },
        home: const MainShell(),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  final _controller = WeatherController();

  /// Sekme değişiminde yeni sayfa belirerek gelir.
  late final _tabFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
    if (!MediaQuery.disableAnimationsOf(context)) _tabFade.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    _tabFade.dispose();
    super.dispose();
  }

  void _handleSelectCity(SavedLocation location) {
    _selectTab(0);
    _controller.load(location.place);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => _buildShell(),
    );
  }

  Widget _buildShell() {
    // Palet MaterialApp.builder'da seçilir; burada yalnızca yeniden kurulum anahtarı.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final data = _controller.data;
    final isLoading = _controller.isLoading;
    final errorMessage = _controller.error;

    final skeleton = _controller.showSkeleton;
    final ambience = skeleton
        ? null
        : Ambience(data.condition, isNight: data.isNight);
    // Kurulum sırasında dinleyicileri tetiklememek için kare sonunda.
    if (Ambience.current.value != ambience) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => Ambience.current.value = ambience,
      );
    }
    // İskeletten içeriğe çapraz geçiş.
    Widget dataPage(Widget page) => AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      child: skeleton
          ? const SkeletonScreen(key: ValueKey('skeleton'))
          : KeyedSubtree(key: const ValueKey('page'), child: page),
    );

    final List<Widget> pages = [
      dataPage(
        WeatherScreen(
          data: data,
          place: _controller.place,
          isLoading: isLoading,
          onSelectPlace: _controller.load,
          loadDistricts: _controller.districtWeather,
          onRefresh: _controller.refresh,
        ),
      ),
      dataPage(
        ForecastScreen(
          data: data,
          isLoading: isLoading,
          onRefresh: _controller.refresh,
        ),
      ),
      LocationsScreen(
        savedLocations: _controller.savedLocations,
        onAddCity: _controller.addCity,
        onAddPlace: _controller.addPlace,
        onSuggest: _controller.suggest,
        onReorder: _controller.reorder,
        onSelectCity: _handleSelectCity,
        onRemove: _controller.remove,
        onRefresh: _controller.refreshSaved,
      ),
      dataPage(
        DetailsScreen(
          data: data,
          isLoading: isLoading,
          onRefresh: _controller.refresh,
        ),
      ),
    ];

    // Parlaklık değişince sayfalar yeniden kurulur: sabit (const) widget'lar
    // ve painter'lar da yeni paleti okur. Veri ve seçili sekme korunur.
    return KeyedSubtree(
      key: ValueKey(dark),
      child: _Backdrop(
        ambience: ambience,
        child: _scaffold(pages, errorMessage, ambience),
      ),
    );
  }

  Widget _scaffold(
    List<Widget> pages,
    String? errorMessage,
    Ambience? ambience,
  ) {
    return Scaffold(
      // İçerik yüzen sekme çubuğunun altından kayar.
      extendBody: true,
      body: Stack(
        children: [
          // Tüm sekmeler canlı kalır (scroll konumu korunur); gizlilerin
          // tekrar eden animasyonları TickerMode ile durur.
          FadeTransition(
            opacity: _tabFade,
            child: IndexedStack(
              index: _currentIndex,
              children: [
                for (final (i, page) in pages.indexed)
                  TickerMode(enabled: i == _currentIndex, child: page),
              ],
            ),
          ),
          // API uyarı mesajı
          if (errorMessage != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                // Başlık çubuğunun altında: Ayarlar düğmesini örtmez.
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    kToolbarHeight + 4,
                    16,
                    8,
                  ),
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.orange.shade100,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.alertTriangle,
                            color: Colors.orange.shade700,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              errorMessage,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.orange.shade900,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: _controller.clearError,
                            child: Icon(
                              LucideIcons.x,
                              color: Colors.orange.shade700,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      // Sekme çubuğu çok büyük yazıda taşmasın.
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: FloatingTabBar(
          currentIndex: _currentIndex,
          onTap: _selectTab,
          items: [
            // "Bugün" simgesi seçili ilin anlık havasını gösterir.
            FloatingTabItem(
              icon:
                  ambience?.condition.icon(isNight: ambience.isNight) ??
                  LucideIcons.cloudSun,
              label: 'Bugün',
            ),
            const FloatingTabItem(
              icon: LucideIcons.calendarRange,
              label: 'Tahmin',
            ),
            const FloatingTabItem(
              icon: LucideIcons.mapPinned,
              label: 'Konumlar',
            ),
            const FloatingTabItem(
              icon: LucideIcons.chartSpline,
              label: 'Detaylar',
            ),
          ],
        ),
      ),
    );
  }
}

/// Uygulama zemini: seçili ilin havasına göre yumuşak renk tonu, geçişli.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.ambience, required this.child});

  final Ambience? ambience;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = AppColors.background;
    final dark = AppColors.palette == AppPalette.dark;
    final tint = ambience?.tint;
    final top = tint == null
        ? base
        : Color.lerp(base, tint, dark ? 0.32 : 0.26)!;
    final mid = tint == null
        ? base
        : Color.lerp(base, tint, dark ? 0.12 : 0.08)!;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1200),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, mid, base],
          stops: const [0, 0.45, 1],
        ),
      ),
      child: child,
    );
  }
}
