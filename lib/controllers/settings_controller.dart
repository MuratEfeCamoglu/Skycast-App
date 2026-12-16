import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kullanıcı tercihleri: tema ve erişilebilirlik. Cihazda saklanır.
///
/// Erişilebilirlik ayarları sistem ayarlarının üstüne eklenir: sistemde
/// "hareketi azalt" açıksa uygulamada kapatılamaz.
class SettingsController extends ChangeNotifier {
  static const _prefix = 'settings_v1.';

  ThemeMode _themeMode = ThemeMode.system;
  double _textScale = 1;
  bool _boldText = false;
  bool _reduceMotion = false;
  bool _weatherEffects = true;

  ThemeMode get themeMode => _themeMode;

  /// Sistem yazı boyutunun çarpanı.
  double get textScale => _textScale;
  static const minTextScale = 0.85;
  static const maxTextScale = 1.3;

  bool get boldText => _boldText;
  bool get reduceMotion => _reduceMotion;

  /// Yağmur, kar, güneş ışığı gibi tam ekran hava efektleri.
  bool get weatherEffects => _weatherEffects;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _themeMode =
        ThemeMode.values.asNameMap()[p.getString('${_prefix}theme')] ??
        ThemeMode.system;
    _textScale = (p.getDouble('${_prefix}textScale') ?? 1).clamp(
      minTextScale,
      maxTextScale,
    );
    _boldText = p.getBool('${_prefix}boldText') ?? false;
    _reduceMotion = p.getBool('${_prefix}reduceMotion') ?? false;
    _weatherEffects = p.getBool('${_prefix}weatherEffects') ?? true;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) => _update(
    () => _themeMode = mode,
    (p) => p.setString('${_prefix}theme', mode.name),
  );

  Future<void> setTextScale(double scale) => _update(
    () => _textScale = scale.clamp(minTextScale, maxTextScale),
    (p) => p.setDouble('${_prefix}textScale', _textScale),
  );

  Future<void> setBoldText(bool value) => _update(
    () => _boldText = value,
    (p) => p.setBool('${_prefix}boldText', value),
  );

  Future<void> setReduceMotion(bool value) => _update(
    () => _reduceMotion = value,
    (p) => p.setBool('${_prefix}reduceMotion', value),
  );

  Future<void> setWeatherEffects(bool value) => _update(
    () => _weatherEffects = value,
    (p) => p.setBool('${_prefix}weatherEffects', value),
  );

  Future<void> _update(
    void Function() apply,
    Future<bool> Function(SharedPreferences) persist,
  ) async {
    apply();
    notifyListeners();
    await persist(await SharedPreferences.getInstance());
  }

  /// Sistem ayarlarına kullanıcı tercihlerini ekler (MaterialApp.builder'da).
  MediaQueryData apply(MediaQueryData system) => system.copyWith(
    textScaler: TextScaler.linear(system.textScaler.scale(1) * _textScale),
    boldText: system.boldText || _boldText,
    disableAnimations: system.disableAnimations || _reduceMotion,
  );
}

/// Ayarlara ağacın her yerinden (açılan sayfalar dahil) erişim.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({
    super.key,
    required SettingsController settings,
    required super.child,
  }) : super(notifier: settings);

  static SettingsController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()?.notifier;
}
