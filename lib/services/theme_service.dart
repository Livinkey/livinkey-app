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
import 'package:flutter/painting.dart' show Color;
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/constants.dart';
import 'app_icon_service.dart';

/// Theme ids are plain strings now ("normal", "winter", "christmas", "diwali", ...): the list lives on the server
/// (backend config/festival.themes.js), so a new festival does not need an app update (only its launcher icon does).
const String kThemeNormal = 'normal';
const String kThemeWinter = 'winter';
const String kThemeChristmas = 'christmas';

Color _hex(dynamic v, Color fallback) {
  final s = v?.toString() ?? '';
  if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) return fallback;
  return Color(int.parse('FF${s.substring(1)}', radix: 16));
}

List<Color> _hexList(dynamic v, List<Color> fallback) {
  if (v is! List) return fallback;
  final ok = RegExp(r'^#[0-9a-fA-F]{6}$');
  final out = <Color>[for (final c in v) if (ok.hasMatch(c.toString())) _hex(c, const Color(0xFFFFFFFF))];
  return out.isEmpty ? fallback : out;
}

/// Look of one festival theme, as sent by the server. winter / christmas have no palette (native == true): the app keeps
/// its own artwork for those two.
class FestivalDef {
  final String id;
  final String label;
  final String greeting;
  final bool native;
  final Color accent; // light/mid tone (buttons)
  final Color deep; // dark tone
  final Color ink;
  final Color dark; // page background in the (dark) app
  final String particleType; // snow | petals | sparkle | confetti | hearts | leaves | embers | powder | kites | lanterns
  final List<Color> particleColors;
  final String decorType; // bunting | marigold | lights | lanterns | crescents | hearts
  final List<Color> decorColors;
  final Map<String, dynamic> raw; // the server JSON, kept for the offline cache

  const FestivalDef({
    required this.id,
    this.label = '',
    this.greeting = '',
    this.native = false,
    this.accent = const Color(0xFF92C24A),
    this.deep = const Color(0xFF3F6B1A),
    this.ink = const Color(0xFF14170F),
    this.dark = const Color(0xFF000000),
    this.particleType = 'snow',
    this.particleColors = const [Color(0xFFFFFFFF)],
    this.decorType = 'none',
    this.decorColors = const [Color(0xFFFFFFFF)],
    this.raw = const {},
  });

  static FestivalDef? fromJson(dynamic j) {
    if (j is! Map) return null;
    final id = (j['id'] ?? '').toString();
    if (id.isEmpty) return null;
    final native = j['native'] == true;
    final pal = j['pal'] is Map ? j['pal'] as Map : const {};
    final particles = j['particles'] is Map ? j['particles'] as Map : const {};
    final decor = j['decor'] is Map ? j['decor'] as Map : const {};
    return FestivalDef(
      id: id,
      label: (j['label'] ?? '').toString(),
      greeting: (j['greeting'] ?? '').toString(),
      native: native || pal.isEmpty,
      accent: _hex(pal['a'], const Color(0xFF92C24A)),
      deep: _hex(pal['d'], const Color(0xFF3F6B1A)),
      ink: _hex(pal['ink'], const Color(0xFF14170F)),
      dark: _hex(pal['dark'], const Color(0xFF000000)),
      particleType: (particles['type'] ?? 'snow').toString(),
      particleColors: _hexList(particles['colors'], const [Color(0xFFFFFFFF)]),
      decorType: (decor['type'] ?? 'none').toString(),
      decorColors: _hexList(decor['colors'], const [Color(0xFFFFFFFF)]),
      raw: Map<String, dynamic>.from(j),
    );
  }
}

class AppThemeConfig {
  final String theme;
  final String snow; // effects amount: off | light | normal | heavy
  final String icon;
  final String greeting;
  final String? garlandUrl;
  final String? frostUrl;
  final String version;
  final FestivalDef? def;

  const AppThemeConfig({
    this.theme = kThemeNormal,
    this.snow = 'off',
    this.icon = 'default',
    this.greeting = '',
    this.garlandUrl,
    this.frostUrl,
    this.version = '0',
    this.def,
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
    final theme = (j['theme'] ?? kThemeNormal).toString();
    final def = FestivalDef.fromJson(j['def']);
    // A theme this app version has no idea how to draw (no palette and not winter/christmas) -> normal.
    final known = theme == kThemeWinter || theme == kThemeChristmas || (def != null && !def.native && def.id == theme);
    if (theme != kThemeNormal && !known) return AppThemeConfig.normal;
    return AppThemeConfig(
      theme: theme,
      snow: const ['off', 'light', 'normal', 'heavy'].contains(snow) ? snow : 'off',
      icon: kKnownIcons.contains(j['icon']?.toString()) ? j['icon'].toString() : 'default',
      greeting: (banner['text'] ?? '').toString().trim(),
      garlandUrl: _https(assets['garland']),
      frostUrl: _https(assets['frost']),
      version: (j['version'] ?? '0').toString(),
      def: def,
    );
  }

  /// Stored on the device (the original JSON shape, plus the definition) so the theme works offline.
  Map<String, dynamic> toJson() => {
        'theme': theme,
        'snow': snow,
        'icon': icon,
        'banner': {'text': greeting},
        'assets': {'garland': garlandUrl, 'frost': frostUrl},
        'version': version,
        'def': def?.raw,
      };

  bool get isFestive => theme != kThemeNormal;
  bool get isChristmas => theme == kThemeChristmas;
  bool get isWinter => theme == kThemeWinter;

  /// Accent colour of the festival (used for the greeting chip).
  Color get accent => isChristmas
      ? const Color(0xFFE5484D)
      : isWinter
          ? const Color(0xFF7CC8F2)
          : (def?.accent ?? const Color(0xFF92C24A));

  /// Particles on screen: the developer's amount setting (light / normal / heavy / off).
  /// Snow-like particles are small and many; the bigger festival shapes use fewer.
  int get snowflakes {
    if (!isFestive) return 0;
    final snowLike = isChristmas || isWinter || (def?.particleType == 'snow');
    switch (snow) {
      case 'light':
        return snowLike ? 22 : 12;
      case 'normal':
        return snowLike ? 42 : 22;
      case 'heavy':
        return snowLike ? 80 : 40;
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
