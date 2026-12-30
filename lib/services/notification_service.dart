import 'dart:async';
import 'package:livinkey/models/auth_models.dart';
import '../services/api_service.dart';
import 'app_badge.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final ApiService _api = ApiService();
  final StreamController<List<NotificationModel>> _notificationsController =
      StreamController<List<NotificationModel>>.broadcast();

  List<NotificationModel> _notifications = [];
  int _unreadCount = 0;
  bool _isInitialized = false;
  bool? _lastIsTenant;

  Stream<List<NotificationModel>> get notificationsStream =>
      _notificationsController.stream;

  List<NotificationModel> get notifications => List.from(_notifications);
  int get unreadCount => _unreadCount;

  final StreamController<int> _unreadCountController =
      StreamController<int>.broadcast();
  Stream<int> get unreadCountStream => _unreadCountController.stream;


  List<NotificationModel> _dedupeById(List<NotificationModel> list) {
    final seen = <int>{};
    final out = <NotificationModel>[];
    for (final n in list) {
      if (seen.contains(n.id)) continue;
      seen.add(n.id);
      out.add(n);
    }
    return out;
  }


  /// Initialize (or re-init when role changes). Always refreshes.
  Future<void> initialize({bool isTenant = true}) async {
    // Allow re-init when switching tenant <-> guest
    if (_isInitialized && _lastIsTenant == isTenant) {
      // Already correct role – still refresh so data is fresh
      await refresh(isTenant: isTenant);
      return;
    }
    _isInitialized = true;
    _lastIsTenant = isTenant;
    await refresh(isTenant: isTenant);
  }

  Future<void> refresh({bool isTenant = true}) async {
    try {
      if (isTenant) {
        await _refreshTenant();
      } else {
        await _refreshGuest();
      }
    } catch (e) {
      // swallow – UI will just keep old data
    }
  }

  int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is num) return value.toInt();
    return 0;
  }

  Future<void> _refreshTenant() async {
    try {
      final countRes = await _api.getUnreadTenantCount();
      if (countRes['success'] == true) {
        final count = countRes['unreadCount'] ??
            countRes['unread_count'] ??
            countRes['count'];
        if (count != null) {
          _unreadCount = _safeParseInt(count);
          _unreadCountController.add(_unreadCount);
          // Only on a confirmed server count, so being offline changes nothing.
          await AppBadge.set(_unreadCount);
        }
      }

      final notificationsRes = await _api.getTenantNotifications(limit: 100);
      if (notificationsRes['success'] == true &&
          notificationsRes['data'] != null) {
        final data = notificationsRes['data'];
        if (data is List) {
          _notifications = _dedupeById(
              data.map((n) => NotificationModel.fromJson(n)).toList());
          final listUnread = _notifications.where((n) => !n.isRead).length;
          if (listUnread > _unreadCount) {
            _unreadCount = listUnread;
            _unreadCountController.add(_unreadCount);
            await AppBadge.set(_unreadCount);
          }
          _notificationsController.add(List.from(_notifications));
        }
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _refreshGuest() async {
    try {
      final countRes = await _api.getUnreadGuestCount();
      if (countRes['success'] == true) {
        final count = countRes['unreadCount'] ??
            countRes['unread_count'] ??
            countRes['count'];
        if (count != null) {
          _unreadCount = _safeParseInt(count);
          _unreadCountController.add(_unreadCount);
          // Only on a confirmed server count, so being offline changes nothing.
          await AppBadge.set(_unreadCount);
        }
      }

      final notificationsRes = await _api.getGuestNotifications(limit: 100);
      if (notificationsRes['success'] == true &&
          notificationsRes['data'] != null) {
        final data = notificationsRes['data'];
        if (data is List) {
          _notifications = _dedupeById(
              data.map((n) => NotificationModel.fromJson(n)).toList());
          final listUnread = _notifications.where((n) => !n.isRead).length;
          if (listUnread > _unreadCount) {
            _unreadCount = listUnread;
            _unreadCountController.add(_unreadCount);
            await AppBadge.set(_unreadCount);
          }
          _notificationsController.add(List.from(_notifications));
        }
      }
    } catch (e) {
      // ignore
    }
  }

  /// Fetch unread notifications specifically (preferred for the modal).
  /// Falls back to filtering the cached list if the unread endpoint fails.
  Future<List<NotificationModel>> fetchUnreadNotifications({
    required bool isTenant,
  }) async {
    try {
      final response = isTenant
          ? await _api.getUnreadTenantNotifications(limit: 50)
          : await _api.getUnreadGuestNotifications(limit: 50);

      if (response['success'] == true && response['data'] != null) {
        final data = response['data'];
        if (data is List && data.isNotEmpty) {
          final list = _dedupeById(
              data.map((n) => NotificationModel.fromJson(n)).toList());
          // Ensure they are treated as unread for the modal
          return list.map((n) => n.copyWith(isRead: false)).toList();
        }
      }
    } catch (_) {
      // fall through to cached filter
    }

    // Fallback: filter current list
    return _notifications.where((n) => !n.isRead).toList();
  }

  Future<void> markAsRead(int id, {bool isTenant = true}) async {
    try {
      final response = isTenant
          ? await _api.markTenantNotificationRead(id)
          : await _api.markGuestNotificationRead(id);
      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to mark notification as read');
      }

      final index = _notifications.indexWhere((n) => n.id == id);
      if (index != -1) {
        _notifications[index] = _notifications[index].copyWith(isRead: true);
        _unreadCount = _unreadCount > 0 ? _unreadCount - 1 : 0;
        _unreadCountController.add(_unreadCount);
        _notificationsController.add(List.from(_notifications));
        await AppBadge.set(_unreadCount);
      }
      await refresh(isTenant: isTenant);
    } catch (e) {
      // ignore
    }
  }

  Future<void> markAllAsRead({bool isTenant = true}) async {
    try {
      final response = isTenant
          ? await _api.markAllTenantNotificationsRead()
          : await _api.markAllGuestNotificationsRead();
      if (response['success'] != true) {
        throw Exception(response['message'] ?? 'Failed to mark notifications as read');
      }

      _notifications =
          _notifications.map((n) => n.copyWith(isRead: true)).toList();
      _unreadCount = 0;
      _unreadCountController.add(0);
      _notificationsController.add(List.from(_notifications));
      await AppBadge.set(0);
      await refresh(isTenant: isTenant);
    } catch (e) {
      // ignore
    }
  }

  Future<void> deleteNotification(int id, {bool isTenant = true}) async {
    try {
      final response = isTenant
          ? await _api.deleteTenantNotification(id)
          : await _api.deleteGuestNotification(id);

      if (response['success'] == true) {
        _notifications.removeWhere((n) => n.id == id);
        _notificationsController.add(List.from(_notifications));
        await refresh(isTenant: isTenant);
      } else {
        throw Exception(response['message'] ?? 'Failed to delete notification');
      }
    } catch (e) {
      rethrow;
    }
  }

  List<NotificationModel> get unreadNotifications =>
      _notifications.where((n) => !n.isRead).toList();

  /// Reset so next login / role switch can re-initialize cleanly
  void reset() {
    _isInitialized = false;
    _lastIsTenant = null;
    _notifications = [];
    _unreadCount = 0;
  }

  void dispose() {
    _notificationsController.close();
    _unreadCountController.close();
  }
}
