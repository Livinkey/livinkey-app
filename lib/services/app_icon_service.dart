// lib/services/app_icon_service.dart
//
// Switches the launcher (home-screen) icon to the one chosen in Admin > Developer console > App theme.
// All icons are bundled in the app build; this only flips between them.
//
//  * iOS     : UIApplication.setAlternateIconName. iOS always shows its own "You have changed the icon" popup - that
//              cannot be removed. It is only triggered when the icon really changes.
//  * Android : enables one <activity-alias> and disables the others (see AndroidManifest.xml / LivinkeyActivity.kt).
//              Some launchers restart the app when that happens, so on Android the switch is made when the app goes to
//              the background, never while a tenant is in the middle of something.
//
// Unknown names fall back to "default". Every call is wrapped: an icon problem must never affect the app.
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keep in sync with: LivinkeyActivity.kt, AndroidManifest.xml, AppDelegate.swift and the backend list APP_ICONS.
const List<String> kKnownIcons = [
  'default',
  'christmas',
  'winter',
  'ramadan',
  'eid',
  'newyear',
  'lohri',
  'sankranti',
  'republic',
  'independence',
  'valentine',
  'shivratri',
  'holi',
  'easter',
  'baisakhi',
  'rakhi',
  'onam',
  'janmashtami',
  'ganesh',
  'navratri',
  'dussehra',
  'halloween',
  'diwali',
  'gurpurab',
];

class AppIconService {
  static final AppIconService _instance = AppIconService._internal();
  factory AppIconService() => _instance;
  AppIconService._internal();

  static const MethodChannel _channel = MethodChannel('com.livinkey.app/app_icon');

  String? _desired;
  bool _busy = false;

  bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Remember which icon is wanted. iOS applies it right away; Android applies it when the app is backgrounded.
  Future<void> sync(String? wanted) async {
    if (!_supported) return;
    final name = (wanted != null && kKnownIcons.contains(wanted)) ? wanted : 'default';
    _desired = name;
    if (Platform.isIOS) await _apply(name);
  }

  /// Called when the app moves to the background (Android applies a pending icon change here).
  Future<void> onBackgrounded() async {
    if (!_supported || !Platform.isAndroid) return;
    final name = _desired;
    if (name != null) await _apply(name);
  }

  Future<void> _apply(String name) async {
    if (_busy) return;
    _busy = true;
    try {
      final current = await _channel.invokeMethod<String>('getIcon');
      if (current == name) return; // already showing it: do nothing
      await _channel.invokeMethod<String>('setIcon', {'name': name});
    } on MissingPluginException {
      // platform code not present (e.g. tests): ignore
    } on PlatformException catch (e) {
      debugPrint('App icon not changed: ${e.message}');
    } catch (_) {
      // never let an icon problem reach the user
    } finally {
      _busy = false;
    }
  }
}
