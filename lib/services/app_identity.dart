// lib/services/app_identity.dart
//
// What this copy of the app tells the server, so the admin panel can show accurate app status:
// a random id created on first run (not tied to the hardware), the phone type and the app version.
import 'dart:math';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppIdentity {
  static const String _key = 'lk_install_id';
  static Future<Map<String, String>>? _headers;

  /// Headers for every API request. Empty on web and desktop: only phones are tracked.
  static Future<Map<String, String>> headers() {
    // One shared future, so requests fired together at start-up cannot create two ids.
    return _headers ??= _build().catchError((Object _) {
      _headers = null; // try again with the next request
      return <String, String>{};
    });
  }

  static Future<Map<String, String>> _build() async {
    final android = defaultTargetPlatform == TargetPlatform.android;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    if (kIsWeb || !(android || ios)) return <String, String>{};

    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_key);
    if (id == null || id.length < 16) {
      final random = Random.secure();
      id = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString(_key, id);
    }

    var version = '';
    try {
      version = (await PackageInfo.fromPlatform()).version;
    } catch (_) {}

    return <String, String>{
      'X-LK-Install-Id': id,
      'X-LK-Platform': android ? 'android' : 'ios',
      if (version.isNotEmpty) 'X-LK-App-Version': version,
    };
  }
}
