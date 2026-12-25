import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/auth_models.dart';
import '../../utils/constants.dart';

/// The app screen a notification type belongs to, or null when it is just a message.
String? notificationRoute(String type) {
  final t = type.toLowerCase();
  if (t.startsWith('bill') || t.startsWith('payment')) return '/tenant-payments';
  if (t.startsWith('maintenance')) return '/tenant-maintenance';
  if (t.startsWith('document') || t == 'efrro_expiry') return '/tenant-documents';
  return null;
}

/// Full-length reader for one notification. Long messages scroll and can be copied.
Future<void> showNotificationDetail(
  BuildContext context,
  NotificationModel notification, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF141414),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheet) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * 0.85),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                notification.title,
                style: const TextStyle(
                    color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, height: 1.3),
              ),
              const SizedBox(height: 6),
              Text(
                DateFormat('d MMM yyyy, h:mm a').format(notification.createdAt.toLocal()),
                style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 12),
              ),
              const Divider(color: Colors.white12, height: 28),
              Flexible(
                child: SingleChildScrollView(
                  child: SelectableText(
                    notification.message,
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.88), fontSize: 15, height: 1.55),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: kLivinkeyGreen,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () {
                    Navigator.pop(sheet);
                    onAction?.call();
                  },
                  child: Text(actionLabel ?? 'Close',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
