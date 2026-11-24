import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'constants.dart';

String getTimeOfDay() {
  final hour = DateTime.now().hour;
  // Always use local device time so the greeting matches the user's timezone
  if (hour >= 5 && hour < 12) return 'Good Morning';
  if (hour >= 12 && hour < 17) return 'Good Afternoon';
  if (hour >= 17 && hour < 21) return 'Good Evening';
  return 'Good Night';
}

String formatDate(DateTime date) {
  return '${date.day} ${_monthName(date.month)}, ${date.year}';
}

String _monthName(int month) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return months[month - 1];
}

String getInitials(String name) {
  if (name.isEmpty) return '';
  final parts = name.trim().split(' ');
  if (parts.length == 1) return parts[0][0].toUpperCase();
  return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
}

void hapticFeedback() {
  HapticFeedback.lightImpact();
}

void hapticSelection() {
  HapticFeedback.selectionClick();
}

/// Serves Cloudinary images resized + compressed (WebP/AVIF where supported) so
/// lists and cards download a few KB instead of multi-MB originals.
String optimizedImageUrl(String url, {int width = 800}) {
  const marker = '/image/upload/';
  final i = url.indexOf(marker);
  if (!url.contains('res.cloudinary.com') || i < 0) return url;
  final rest = url.substring(i + marker.length);
  if (rest.startsWith('f_auto') || rest.startsWith('q_auto') || rest.startsWith('w_')) return url;
  return '${url.substring(0, i + marker.length)}f_auto,q_auto,w_$width,c_limit/$rest';
}
