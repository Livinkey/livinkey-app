// lib/services/maintenance_service.dart
//
// Knows whether Livinkey is under maintenance (set by the developer in the admin console).
//  * polls GET /api/public/maintenance?audience=app every 30 s and when the app returns to the foreground
//  * is also told immediately when any API call answers 503 { code: "MAINTENANCE" }
// MaintenanceOverlay (widgets/common/maintenance_overlay.dart) turns the state into the banner / blocking screen.
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../utils/constants.dart';

class MaintenanceInfo {
  final int id;
  final String title;
  final String message;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool blocking;

  const MaintenanceInfo({
    required this.id,
    required this.title,
    required this.message,
    required this.startsAt,
    required this.endsAt,
    required this.blocking,
  });

  static DateTime? _ms(dynamic v) {
    if (v is num) return DateTime.fromMillisecondsSinceEpoch(v.toInt());
    return null;
  }

  static MaintenanceInfo? fromJson(dynamic j) {
    if (j is! Map) return null;
    return MaintenanceInfo(
      id: (j['id'] as num?)?.toInt() ?? 0,
      title: (j['title'] ?? 'Maintenance').toString(),
      message: (j['message'] ?? '').toString(),
      startsAt: _ms(j['starts_at']),
      endsAt: _ms(j['ends_at']),
      blocking: j['blocking'] == true || j['mode'] == 'block',
    );
  }
}

class MaintenanceState {
  final MaintenanceInfo? active;
  final MaintenanceInfo? upcoming;
  const MaintenanceState({this.active, this.upcoming});
}

class MaintenanceService {
  static final MaintenanceService _instance = MaintenanceService._internal();
  factory MaintenanceService() => _instance;
  MaintenanceService._internal();

  final ValueNotifier<MaintenanceState> state = ValueNotifier<MaintenanceState>(const MaintenanceState());
  final Dio _dio = Dio(BaseOptions(
    baseUrl: kApiBaseUrl,
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 8),
  ));

  Duration _offset = Duration.zero; // server clock minus device clock
  Timer? _timer;
  bool _polling = false;

  /// Current time according to the server (so a wrong phone clock cannot break the countdown).
  DateTime get now => DateTime.now().add(_offset);

  void start() {
    poll();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => poll());
  }

  Future<void> poll() async {
    if (_polling) return;
    _polling = true;
    try {
      final r = await _dio.get('/public/maintenance', queryParameters: {'audience': 'app'});
      final body = r.data;
      if (body is Map && body['data'] is Map) {
        final d = body['data'] as Map;
        final st = d['server_time'];
        if (st is num) {
          _offset = DateTime.fromMillisecondsSinceEpoch(st.toInt()).difference(DateTime.now());
        }
        state.value = MaintenanceState(
          active: MaintenanceInfo.fromJson(d['active']),
          upcoming: MaintenanceInfo.fromJson(d['upcoming']),
        );
      }
    } catch (_) {
      // Offline or server restarting: keep what we know.
    } finally {
      _polling = false;
    }
  }

  /// Called by ApiService when a request was answered with 503 MAINTENANCE.
  void reportBlocked(dynamic maintenance) {
    final info = MaintenanceInfo.fromJson(maintenance);
    if (info == null) {
      poll();
      return;
    }
    if (maintenance is Map && maintenance['server_time'] is num) {
      _offset = DateTime.fromMillisecondsSinceEpoch((maintenance['server_time'] as num).toInt()).difference(DateTime.now());
    }
    state.value = MaintenanceState(active: info, upcoming: state.value.upcoming);
  }
}
