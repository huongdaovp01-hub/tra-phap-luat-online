import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_client.dart';

/// Quản lý cấu hình cục bộ: địa chỉ API backend và chế độ giao diện.
class SettingsProvider extends ChangeNotifier {
  static const String _keyApiBaseUrl = 'settings_api_base_url';
  static const String _keyThemeMode = 'settings_theme_mode';
  static const String _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');

  SharedPreferences? _prefs;
  String _apiBaseUrl;
  ThemeMode _themeMode = ThemeMode.system;
  bool _isLoaded = false;

  SettingsProvider({this._prefs})
      : _apiBaseUrl = resolveDefaultBaseUrl() {
    if (_prefs != null) {
      _readFromPrefs(_prefs!);
    }
  }

  /// Xác định URL backend mặc định theo môi trường biên dịch & nền tảng.
  static String resolveDefaultBaseUrl({
    String? envOverride,
    bool? isWebOverride,
    TargetPlatform? platformOverride,
  }) {
    final envUrl = (envOverride ?? _envApiBaseUrl).trim();
    if (envUrl.isNotEmpty) {
      return LegalApiClient.normalizeBaseUrl(envUrl);
    }
    final web = isWebOverride ?? kIsWeb;
    final platform = platformOverride ?? defaultTargetPlatform;
    if (!web && platform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  String get apiBaseUrl => _apiBaseUrl;
  String get defaultApiBaseUrl => resolveDefaultBaseUrl();
  ThemeMode get themeMode => _themeMode;
  bool get isLoaded => _isLoaded;

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    _readFromPrefs(_prefs!);
    notifyListeners();
  }

  void _readFromPrefs(SharedPreferences prefs) {
    final savedUrl = prefs.getString(_keyApiBaseUrl);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _apiBaseUrl = LegalApiClient.normalizeBaseUrl(savedUrl);
    } else {
      _apiBaseUrl = resolveDefaultBaseUrl();
    }

    final savedTheme = prefs.getString(_keyThemeMode);
    _themeMode = _parseThemeMode(savedTheme);
    _isLoaded = true;
  }

  Future<void> setApiBaseUrl(String rawUrl) async {
    final normalized = LegalApiClient.normalizeBaseUrl(rawUrl);
    final nextUrl = normalized.isEmpty ? resolveDefaultBaseUrl() : normalized;
    _apiBaseUrl = nextUrl;
    notifyListeners();

    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    if (nextUrl == resolveDefaultBaseUrl()) {
      await prefs.remove(_keyApiBaseUrl);
    } else {
      await prefs.setString(_keyApiBaseUrl, nextUrl);
    }
  }

  Future<void> resetApiBaseUrl() async {
    await setApiBaseUrl(resolveDefaultBaseUrl());
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();

    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setString(_keyThemeMode, _serializeThemeMode(mode));
  }

  static ThemeMode _parseThemeMode(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String _serializeThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}
