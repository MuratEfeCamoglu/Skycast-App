import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'controllers/weather_controller.dart';
import 'models/weather_models.dart';
import 'screens/weatherscreen.dart';
import 'screens/forecast.dart';
import 'screens/locations.dart';
import 'screens/details.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Skycast Weather',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  final _controller = WeatherController();

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleSelectCity(SavedLocation location) {
    setState(() => _currentIndex = 0);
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
    final data = _controller.data;
    final isLoading = _controller.isLoading;
    final errorMessage = _controller.error;

    final List<Widget> pages = [
      WeatherScreen(data: data, place: _controller.place, isLoading: isLoading),
      ForecastScreen(data: data, isLoading: isLoading),
      LocationsScreen(
        savedLocations: _controller.savedLocations,
        onAddCity: _controller.addCity,
        onSelectCity: _handleSelectCity,
        onRemove: _controller.remove,
      ),
      DetailsScreen(data: data, place: _controller.place, isLoading: isLoading),
    ];

    return Scaffold(
      body: Stack(
        children: [
          pages[_currentIndex],
          // API uyarı mesajı
          if (errorMessage != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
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
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(LucideIcons.home),
              selectedIcon: Icon(LucideIcons.home, color: AppColors.primary),
              label: 'Bugün',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.calendar),
              selectedIcon: Icon(
                LucideIcons.calendar,
                color: AppColors.primary,
              ),
              label: 'Tahmin',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.mapPin),
              selectedIcon: Icon(LucideIcons.mapPin, color: AppColors.primary),
              label: 'Konumlar',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.menu),
              selectedIcon: Icon(LucideIcons.menu, color: AppColors.primary),
              label: 'Detaylar',
            ),
          ],
        ),
      ),
    );
  }
}
