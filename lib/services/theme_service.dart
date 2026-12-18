// lib/services/theme_service.dart
//
// Which look the app has (normal / winter / christmas) and which launcher icon it shows, chosen by the developer in
// Admin > Developer console > App theme. Works like maintenance_service.dart:
//  * the last value is cached on the device (shared_preferences), so the app starts in the right theme, even offline;
//  * GET /api/public/app-config is fetched on app start and whenever the app returns to the foreground;
//  * if the fetch fails or the theme is unknown the app keeps its cached theme, or falls back to "normal". It never throws.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/constants.dart';
import 'app_icon_service.dart';

enum AppThemeId { normal, winter, christmas }

AppThemeId appThemeFromName(dynamic v) {
  switch (v?.toString()) {
    case 'winter':
      return AppThemeId.winter;
    case 'christmas':
      return AppThemeId.christmas;
    default:
      return AppThemeId.normal; // unknown or missing -> normal
  }
}

class AppThemeConfig {
  final AppThemeId theme;
  final String snow; // off | light | normal | heavy
  final String icon;
  final String greeting;
  final String? garlandUrl;
  final String? frostUrl;
  final String version;

  const AppThemeConfig({
    this.theme = AppThemeId.normal,
    this.snow = 'off',
    this.icon = 'default',
    this.greeting = '',
    this.garlandUrl,
    this.frostUrl,
    this.version = '0',
  });

  static const AppThemeConfig normal = AppThemeConfig();

  static String? _https(dynamic v) {
    final s = v?.toString() ?? '';
    return s.startsWith('https://') ? s : null; // images are only ever loaded over https
  }

  factory AppThemeConfig.fromJson(dynamic j) {
    if (j is! Map) return AppThemeConfig.normal;
    final assets = j['assets'] is Map ? j['assets'] as Map : const {};
    final banner = j['banner'] is Map ? j['banner'] as Map : const {};
    final snow = (j['snow'] ?? 'off').toString();
    return AppThemeConfig(
      theme: appThemeFromName(j['theme']),
      snow: const ['off', 'light', 'normal', 'heavy'].contains(snow) ? snow : 'off',
      icon: kKnownIcons.contains(j['icon']?.toString()) ? j['icon'].toString() : 'default',
      greeting: (banner['text'] ?? '').toString().trim(),
      garlandUrl: _https(assets['garland']),
      frostUrl: _https(assets['frost']),
      version: (j['version'] ?? '0').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'theme': theme.name,
        'snow': snow,
        'icon': icon,
        'banner': {'text': greeting},
        'assets': {'garland': garlandUrl, 'frost': frostUrl},
        'version': version,
      };

  bool get isFestive => theme != AppThemeId.normal;

  /// Falling snow only exists in the winter and christmas themes.
  int get snowflakes {
    if (!isFestive) return 0;
    switch (snow) {
      case 'light':
        return 22;
      case 'normal':
        return 42;
      case 'heavy':
        return 80;
      default:
        return 0;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is AppThemeConfig &&
      other.theme == theme &&
      other.snow == snow &&
      other.icon == icon &&
      other.greeting == greeting &&
      other.garlandUrl == garlandUrl &&
      other.frostUrl == frostUrl &&
      other.version == version;

  @override
  int get hashCode => Object.hash(theme, snow, icon, greeting, garlandUrl, frostUrl, version);
}

class ThemeService {
  static final ThemeService _instance = ThemeService._internal();
  factory ThemeService() => _instance;
  ThemeService._internal();

  static const String _prefsKey = 'lk_app_theme_config';

  final ValueNotifier<AppThemeConfig> config = ValueNotifier<AppThemeConfig>(AppThemeConfig.normal);
  final Dio _dio = Dio(BaseOptions(
    baseUrl: kApiBaseUrl,
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 8),
  ));

  bool _fetching = false;
  DateTime? _lastFetch;

  /// Reads the cached theme (a few milliseconds). Call once before runApp so there is no flash of the wrong theme.
  Future<void> loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        config.value = AppThemeConfig.fromJson(jsonDecode(raw));
        unawaited(AppIconService().sync(config.value.icon));
      }
    } catch (_) {
      // corrupt cache: stay on the normal theme
    }
  }

  /// First fetch, right after the app starts.
  void start() => refresh(force: true);

  /// Fetches the current theme. Called on start and each time the app comes back to the foreground.
  /// Calls closer than 10 seconds apart are skipped.
  Future<void> refresh({bool force = false}) async {
    if (_fetching) return;
    final last = _lastFetch;
    if (!force && last != null && DateTime.now().difference(last) < const Duration(seconds: 10)) return;
    _fetching = true;
    try {
      final r = await _dio.get('/public/app-config');
      final body = r.data;
      if (body is Map && body['data'] is Map) {
        _lastFetch = DateTime.now();
        final next = AppThemeConfig.fromJson(body['data']);
        if (next != config.value) {
          config.value = next;
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(_prefsKey, jsonEncode(next.toJson()));
          } catch (_) {}
        }
        unawaited(AppIconService().sync(next.icon));
      }
    } catch (_) {
      // offline / server restarting: keep what we have
    } finally {
      _fetching = false;
    }
  }
}
