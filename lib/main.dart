import 'widgets/common/notification_detail_sheet.dart';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:livinkey/screens/tenant/documents_screen.dart';
import 'package:livinkey/screens/tenant/maintenance_screen.dart';
import 'package:livinkey/screens/tenant/payments_screen.dart';
import 'package:livinkey/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/tenant/tenant_screen.dart';
import 'screens/guest/guest_screen.dart';
import 'services/api_service.dart';
import 'services/deep_link_service.dart';
import 'services/app_events.dart';
import 'models/auth_models.dart';
import 'widgets/livinkey_logo.dart' hide kLivinkeyBlack, kLivinkeyGreen;
import 'services/push_notification_service.dart';
import 'services/notification_service.dart';
import 'widgets/common/unread_notifications_modal.dart';
import 'services/maintenance_service.dart';
import 'widgets/common/maintenance_overlay.dart';
import 'services/theme_service.dart';
import 'services/app_icon_service.dart';
import 'utils/theme.dart';
import 'widgets/common/seasonal_overlay.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Last known app theme (cached on the device) so the first frame already has the right look, even offline.
  await ThemeService().loadCached();

  // Paint the first frame immediately; everything else starts in the background.
  runApp(const LivinkeyApp());

  // Wake the server up while the splash screen is showing (hosting may be asleep).
  ApiService.warmUp();

  // Maintenance announcements / maintenance mode set by the developer.
  MaintenanceService().start();

  // Seasonal theme + launcher icon chosen by the developer in the admin panel.
  ThemeService().start();

  // Firebase is only needed after login, so it must not block the first frame.
  PushNotificationService().initializeFirebaseOnly();
  DeepLinkService().init();
}

class LivinkeyApp extends StatelessWidget {
  const LivinkeyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Rebuilds only when the developer changes the app theme (ThemeService notifies on real changes only).
    return ValueListenableBuilder<AppThemeConfig>(
      valueListenable: ThemeService().config,
      builder: (context, themeCfg, _) => MaterialApp(
      title: 'Livinkey',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: AppTheme.forConfig(themeCfg),
      // Keeps layouts intact on phones/tablets with very large or very small
      // system font sizes, and keeps content readable on wide screens.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final clamped = mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.2);
        return MaintenanceOverlay(
          child: SeasonalOverlay(
            child: MediaQuery(
              data: mq.copyWith(textScaler: clamped),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      home: const AuthGuard(),
      navigatorObservers: [RouteObserver()],
      routes: {
        '/tenant-home': (context) => const TenantScreen(),
        '/tenant-payments': (context) => const PaymentsScreen(),
        '/tenant-maintenance': (context) => const MaintenanceScreen(),
        '/tenant-documents': (context) => const DocumentsScreen(),
      },
      ),
    );
  }
}

class AuthGuard extends StatefulWidget {
  const AuthGuard({super.key});

  @override
  State<AuthGuard> createState() => _AuthGuardState();
}

class _AuthGuardState extends State<AuthGuard> with WidgetsBindingObserver {
  bool _isLoading = true;
  String? _initialRoute;
  final ApiService _api = ApiService();
  bool _isTenant = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAuth();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // App came back to foreground: refresh everything quietly
      MaintenanceService().poll();
      ThemeService().refresh(); // seasonal theme / icon set in the admin panel
      _onAppResumed();
      AppEvents.requestRefresh();
    } else if (state == AppLifecycleState.paused) {
      AppIconService().onBackgrounded(); // Android switches the launcher icon only when the app is in the background
    }
  }

  bool _isShowingUnreadModal = false;

  Future<void> _onAppResumed() async {
    if (_initialRoute == 'guest') {
      await PushNotificationService().onAppResumed(isTenant: false);
      await NotificationService().refresh(isTenant: false);
      await _showUnreadModalIfNeeded(isTenant: false);
    }
    // TenantScreen owns the tenant modal queue (agreement first, notifications second).
    // Do not show a tenant notification modal here, otherwise it can race the
    // mandatory agreement dialog.

  }

  Future<void> _showUnreadModalIfNeeded({required bool isTenant}) async {
    // Wait for the navigator + home screen to be fully ready
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    if (_isShowingUnreadModal) return;

    // Prefer the dedicated unread endpoint (matches the bell badge source)
    List<NotificationModel> unread =
        await NotificationService().fetchUnreadNotifications(isTenant: isTenant);

    // Fallback: if count says there are unread but list is empty, refresh once more
    if (unread.isEmpty && NotificationService().unreadCount > 0) {
      await NotificationService().refresh(isTenant: isTenant);
      unread = await NotificationService()
          .fetchUnreadNotifications(isTenant: isTenant);
      if (unread.isEmpty) {
        // Last resort: use whatever is in the local cache marked unread
        unread = NotificationService().unreadNotifications;
      }
    }

    if (unread.isEmpty) return;

    final nav = navigatorKey.currentState;
    final navContext = navigatorKey.currentContext;
    if (nav == null || navContext == null) return;
    if (!navContext.mounted) return;

    _isShowingUnreadModal = true;
    try {
      await showDialog(
        context: navContext,
        barrierDismissible: true,
        useRootNavigator: true,
        builder: (_) => UnreadNotificationsModal(
          notifications: unread,
          isTenant: isTenant,
          onMarkAllRead: () async {
            await NotificationService().markAllAsRead(isTenant: isTenant);
          },
          onTapNotification: (notification) async {
            await NotificationService()
                .markAsRead(notification.id, isTenant: isTenant);
            _navigateFromNotification(notification);
          },
        ),
      );
    } finally {
      _isShowingUnreadModal = false;
    }
  }

  void _navigateFromNotification(NotificationModel notification) {
    final type = (notification.type ?? '').toLowerCase();
    final nav = navigatorKey.currentState;
    if (nav == null) return;

    switch (type) {
      case 'bill_created':
      case 'bill_paid':
      case 'bill_partially_paid':
      case 'bill_fine_applied':
      case 'payment_reminder':
      case 'payment':
        nav.pushNamed('/tenant-payments');
        break;
      case 'maintenance_created':
      case 'maintenance_started':
      case 'maintenance_completed':
      case 'maintenance_reminder':
      case 'maintenance':
        nav.pushNamed('/tenant-maintenance');
        break;
      case 'document_reminder':
      case 'document_approved':
      case 'document_rejected':
      case 'efrro_expiry':
      case 'document':
        nav.pushNamed('/tenant-documents');
        break;
      default:
        // A plain message: show all of it instead of jumping to Home.
        showNotificationDetail(nav.context, notification);
    }
  }

  Future<void> _checkAuth() async {
    await _api.init();

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = await _api.getToken();
      final userJson = prefs.getString(kStorageUser);
      final role = prefs.getString(kStorageRole);

      if (token != null && token.isNotEmpty && userJson != null) {
        try {
          final user = UserModel.fromJson(jsonDecode(userJson));

          if (role == 'tenant' || user.role == 'tenant') {
            _initialRoute = 'tenant';
            _isTenant = true;
          } else if (role == 'guest' || user.role == 'guest') {
            _initialRoute = 'guest';
            _isTenant = false;
          } else {
            _initialRoute = 'splash';
          }
        } catch (e) {
          _initialRoute = 'splash';
        }
      } else {
        _initialRoute = 'splash';
      }
    } catch (e) {
      _initialRoute = 'splash';
    }

    if (mounted) {
      setState(() => _isLoading = false);

      // After first paint, if user is logged in, refresh + show modal
      if (_initialRoute == 'guest') {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await NotificationService().initialize(isTenant: false);
          await PushNotificationService().initialize();
          await PushNotificationService().retryPendingToken();
          await NotificationService().refresh(isTenant: false);
          await _showUnreadModalIfNeeded(isTenant: false);
        });
      }
      // TenantScreen performs its own serialized startup sequence so that the
      // mandatory agreement can never overlap the unread-notifications modal.

    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: kLivinkeyBlack,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(kLivinkeyGreen),
              ),
              const SizedBox(height: 16),
              Text(
                'Loading...',
                style: TextStyle(color: Colors.white.withOpacity(0.5)),
              ),
            ],
          ),
        ),
      );
    }

    switch (_initialRoute) {
      case 'tenant':
        return const TenantScreen();
      case 'guest':
        return const GuestScreen();
      default:
        return const SplashScreen();
    }
  }
}