import 'dart:math' as math;
import 'package:flutter/material.dart';

/// One story as sent by GET /stories/feed.
class Story {
  final int id;
  final String type; // text | image | video
  final String? text;
  final String font; // modern | classic | serif | script | bold | mono
  final String background; // "#rrggbb" or "linear-gradient(135deg,#a,#b)"
  final Color textColor;
  final TextAlign textAlign;
  final String? mediaUrl;
  final String? thumbUrl;
  final String? caption;
  final int durationSec;
  final DateTime createdAt;
  final DateTime expiresAt;
  bool viewed;

  Story({
    required this.id,
    required this.type,
    this.text,
    this.font = 'modern',
    this.background = '#1f2a1c',
    this.textColor = Colors.white,
    this.textAlign = TextAlign.center,
    this.mediaUrl,
    this.thumbUrl,
    this.caption,
    this.durationSec = 6,
    required this.createdAt,
    required this.expiresAt,
    this.viewed = false,
  });

  factory Story.fromJson(Map<String, dynamic> j) {
    Color color = Colors.white;
    final tc = (j['text_color'] ?? '').toString();
    if (RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(tc)) {
      color = Color(int.parse('FF${tc.substring(1)}', radix: 16));
    }
    TextAlign align = TextAlign.center;
    switch ((j['text_align'] ?? 'center').toString()) {
      case 'left':
        align = TextAlign.left;
        break;
      case 'right':
        align = TextAlign.right;
        break;
    }
    return Story(
      id: (j['id'] as num).toInt(),
      type: (j['type'] ?? 'text').toString(),
      text: j['text']?.toString(),
      font: (j['font'] ?? 'modern').toString(),
      background: (j['background'] ?? '#1f2a1c').toString(),
      textColor: color,
      textAlign: align,
      mediaUrl: j['media_url']?.toString(),
      thumbUrl: j['thumb_url']?.toString(),
      caption: (j['caption'] == null || j['caption'].toString().trim().isEmpty) ? null : j['caption'].toString(),
      durationSec: ((j['duration_sec'] ?? 6) as num).toInt().clamp(3, 30),
      createdAt: DateTime.tryParse((j['created_at'] ?? '').toString())?.toLocal() ?? DateTime.now(),
      expiresAt: DateTime.tryParse((j['expires_at'] ?? '').toString())?.toLocal() ?? DateTime.now().add(const Duration(hours: 24)),
      viewed: j['viewed'] == true,
    );
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  /// Same text sizing rule as the admin preview (fraction of the screen width).
  double get textFraction {
    final n = (text ?? '').length;
    if (n < 60) return 0.105;
    if (n < 140) return 0.082;
    if (n < 260) return 0.068;
    return 0.056;
  }

  /// Colour or gradient for text stories.
  BoxDecoration get backgroundDecoration {
    final solid = RegExp(r'^#[0-9a-fA-F]{6}$');
    if (solid.hasMatch(background)) {
      return BoxDecoration(color: Color(int.parse('FF${background.substring(1)}', radix: 16)));
    }
    final angle = double.tryParse(RegExp(r'(\d{1,3})deg').firstMatch(background)?.group(1) ?? '') ?? 135;
    final colors = RegExp(r'#[0-9a-fA-F]{6}')
        .allMatches(background)
        .map((m) => Color(int.parse('FF${m.group(0)!.substring(1)}', radix: 16)))
        .toList();
    if (colors.length < 2) return const BoxDecoration(color: Color(0xFF1F2A1C));
    final rad = (angle - 90) * math.pi / 180;
    final dx = math.cos(rad), dy = math.sin(rad);
    return BoxDecoration(
      gradient: LinearGradient(begin: Alignment(-dx, -dy), end: Alignment(dx, dy), colors: colors),
    );
  }
}

class StoryFeed {
  final List<Story> stories;
  final int unseenCount;
  final int firstUnseenIndex;

  StoryFeed({required this.stories, required this.unseenCount, required this.firstUnseenIndex});

  factory StoryFeed.fromJson(Map<String, dynamic> j) {
    final list = (j['stories'] as List? ?? [])
        .whereType<Map>()
        .map((m) => Story.fromJson(Map<String, dynamic>.from(m)))
        .where((s) => !s.isExpired)
        .toList();
    final idx = list.indexWhere((s) => !s.viewed);
    return StoryFeed(
      stories: list,
      unseenCount: list.where((s) => !s.viewed).length,
      firstUnseenIndex: idx < 0 ? 0 : idx,
    );
  }

  bool get isEmpty => stories.isEmpty;
  bool get hasUnseen => unseenCount > 0;
  Story? get preview => stories.isEmpty ? null : stories.last;
}
