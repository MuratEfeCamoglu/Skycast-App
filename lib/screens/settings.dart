import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../controllers/settings_controller.dart';
import '../theme/app_theme.dart';

/// Tema ve erişilebilirlik ayarları; değişiklikler anında uygulanır ve saklanır.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    // Ayrı sayfa olarak açılır: zemini kendisi çizer. Tema değişince
    // const parçalar da yeni paleti alsın diye parlaklığa göre yeniden kurulur.
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          key: ValueKey(dark),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            const _SectionHeader('GÖRÜNÜM'),
            _Group(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Text('Uygulama teması', style: _titleStyle),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(LucideIcons.smartphone, size: 16),
                          label: Text('Sistem'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(LucideIcons.sun, size: 16),
                          label: Text('Açık'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(LucideIcons.moon, size: 16),
                          label: Text('Koyu'),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (s) => settings.setThemeMode(s.first),
                    ),
                  ),
                ),
                _SwitchRow(
                  icon: LucideIcons.cloudSnow,
                  title: 'Hava durumu efektleri',
                  subtitle:
                      'Seçili ilin havasına göre ekranda yağmur, kar, güneş '
                      'ışığı ve bulutlar.',
                  value: settings.weatherEffects,
                  onChanged: settings.setWeatherEffects,
                ),
              ],
            ),
            const SizedBox(height: 24),
            const _SectionHeader('ERİŞİLEBİLİRLİK'),
            _Group(
              children: [
                _TextSizeRow(settings: settings),
                _divider,
                _SwitchRow(
                  icon: LucideIcons.bold,
                  title: 'Kalın yazı',
                  value: settings.boldText,
                  onChanged: settings.setBoldText,
                ),
                _divider,
                _SwitchRow(
                  icon: LucideIcons.pause,
                  title: 'Hareketi azalt',
                  subtitle:
                      MediaQuery.of(context).disableAnimations &&
                          !settings.reduceMotion
                      ? 'Cihaz ayarlarında açık.'
                      : 'Animasyonları ve hava efektlerini durdurur.',
                  value: settings.reduceMotion,
                  onChanged: settings.setReduceMotion,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Yazı boyutu ve hareket ayarları cihazınızın erişilebilirlik '
                'ayarlarına eklenir.',
                style: AppText.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static TextStyle get _titleStyle => TextStyle(
    fontSize: 17,
    letterSpacing: -0.4,
    color: AppColors.textPrimary,
  );

  static Widget get _divider => Padding(
    padding: const EdgeInsets.only(left: 52),
    child: Divider(height: 0.5, thickness: 0.5, color: AppColors.separator),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Semantics(header: true, child: Text(text, style: AppText.overline)),
  );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: cardDecoration(),
    clipBehavior: Clip.antiAlias,
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: ListTile(
        minTileHeight: 52,
        leading: Icon(icon, size: 20, color: AppColors.primary),
        title: Text(title, style: SettingsScreen._titleStyle),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, style: AppText.caption.copyWith(fontSize: 13)),
        trailing: Switch.adaptive(value: value, onChanged: onChanged),
        onTap: () => onChanged(!value),
      ),
    );
  }
}

class _TextSizeRow extends StatelessWidget {
  const _TextSizeRow({required this.settings});

  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    final percent = (settings.textScale * 100).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.type, size: 20, color: AppColors.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Text('Yazı boyutu', style: SettingsScreen._titleStyle),
              ),
              Text('%$percent', style: AppText.caption.copyWith(fontSize: 13)),
            ],
          ),
          Row(
            children: [
              const ExcludeSemantics(
                child: Text('A', style: TextStyle(fontSize: 12)),
              ),
              Expanded(
                child: Slider.adaptive(
                  value: settings.textScale,
                  min: SettingsController.minTextScale,
                  max: SettingsController.maxTextScale,
                  divisions: 9,
                  label: '%$percent',
                  semanticFormatterCallback: (v) =>
                      'Yazı boyutu yüzde ${(v * 100).round()}',
                  onChanged: settings.setTextScale,
                ),
              ),
              const ExcludeSemantics(
                child: Text('A', style: TextStyle(fontSize: 20)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
