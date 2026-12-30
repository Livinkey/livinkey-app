import 'package:flutter/foundation.dart' show kIsWeb, debugPrint, defaultTargetPlatform, TargetPlatform;
import 'package:app_badge_plus/app_badge_plus.dart';

/// Keeps the number on the app icon equal to the unread count (0 removes it).
/// iOS never clears this number by itself: whatever a push sets stays on the
/// icon until the app overwrites it.
class AppBadge {
  static Future<void> set(int count) async {
    if (kIsWeb) return;
    try {
      // Only some Android launchers support badges; iOS always does.
      if (defaultTargetPlatform == TargetPlatform.android &&
          !await AppBadgePlus.isSupported()) {
        return;
      }
      await AppBadgePlus.updateBadge(count < 0 ? 0 : count);
    } catch (e) {
      debugPrint('App badge update failed: $e');
    }
  }
}
