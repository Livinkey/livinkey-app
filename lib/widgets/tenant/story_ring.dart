import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/story.dart';
import '../../screens/tenant/story_viewer_screen.dart';
import '../../services/api_service.dart';
import '../../services/app_events.dart';
import '../../utils/constants.dart';

/// Round story button for the home app bar.
///  - green ring + small count  : there are stories you have not watched yet
///  - grey ring                 : everything watched (tap to watch again, until they expire)
///  - the circle shows a preview of the newest story
///  - nothing is drawn when there are no live stories
class StoryRing extends StatefulWidget {
  const StoryRing({super.key});

  @override
  State<StoryRing> createState() => _StoryRingState();
}

class _StoryRingState extends State<StoryRing> {
  final ApiService _api = ApiService();
  StoryFeed? _feed;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    AppEvents.refreshTick.addListener(_load);
    AppEvents.openStoryTick.addListener(_onOpenRequested);
    _load();
  }

  @override
  void dispose() {
    AppEvents.refreshTick.removeListener(_load);
    AppEvents.openStoryTick.removeListener(_onOpenRequested);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await _api.getStoriesFeed();
      if (!mounted) return;
      if (res['success'] == true && res['data'] is Map) {
        setState(() => _feed = StoryFeed.fromJson(Map<String, dynamic>.from(res['data'] as Map)));
        if (AppEvents.storyPending) _onOpenRequested();
      }
    } catch (_) {
      // stories are optional: a failed refresh just keeps what is shown
    }
  }

  void _onOpenRequested() {
    if (!AppEvents.storyPending) return;
    final feed = _feed;
    if (feed == null) {
      _load(); // opens as soon as the feed is here
      return;
    }
    AppEvents.storyPending = false;
    if (!feed.isEmpty) _open();
  }

  void _open() {
    final feed = _feed;
    if (feed == null || feed.isEmpty || _opening) return;
    _opening = true;
    // start at the first unwatched story, or at the beginning when all are watched
    final start = feed.hasUnseen ? feed.firstUnseenIndex : 0;
    Navigator.of(context)
        .push(PageRouteBuilder(
          opaque: true,
          transitionDuration: const Duration(milliseconds: 220),
          pageBuilder: (_, __, ___) => StoryViewerScreen(
            stories: feed.stories,
            initialIndex: start,
            onViewed: (s) {
              if (!s.viewed) {
                s.viewed = true;
                _api.markStoryViewed(s.id);
              }
            },
          ),
          transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(a), child: child)),
        ))
        .whenComplete(() {
      _opening = false;
      if (mounted) {
        setState(() => _feed = StoryFeed(
              stories: feed.stories,
              unseenCount: feed.stories.where((s) => !s.viewed).length,
              firstUnseenIndex: feed.stories.indexWhere((s) => !s.viewed).clamp(0, feed.stories.length),
            ));
        _load(); // pick up anything posted meanwhile
      }
    });
  }

  Widget _preview(Story s) {
    if (s.type == 'text') {
      return Container(
        decoration: s.backgroundDecoration,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(3),
        child: Text(
          (s.text ?? '').replaceAll('\n', ' '),
          maxLines: 3,
          overflow: TextOverflow.clip,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(fontSize: 6.5, color: s.textColor, fontWeight: FontWeight.w700, height: 1.1),
        ),
      );
    }
    final url = s.thumbUrl ?? s.mediaUrl;
    if (url == null) return Container(color: const Color(0xFF222222), child: Image.asset(kGeneralLogo, fit: BoxFit.contain));
    return Stack(fit: StackFit.expand, children: [
      Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: const Color(0xFF222222))),
      if (s.type == 'video') const Align(alignment: Alignment.center, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final feed = _feed;
    final latest = feed?.preview;
    if (feed == null || feed.isEmpty || latest == null) return const SizedBox.shrink();
    final unseen = feed.hasUnseen;

    return Semantics(
      button: true,
      label: unseen ? 'New stories from Livinkey' : 'Watch stories again',
      child: GestureDetector(
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 46, height: 46,
              padding: const EdgeInsets.all(2.6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: unseen
                    ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kLivinkeyGreen, Color(0xFFF5C84B)])
                    : null,
                color: unseen ? null : Colors.white.withOpacity(0.28),
              ),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: kLivinkeyBlack),
                child: ClipOval(child: _preview(latest)),
              ),
            ),
            if (unseen && feed.unseenCount > 0)
              Positioned(
                right: -2, top: -3,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: kLivinkeyGreen, borderRadius: BorderRadius.circular(9), border: Border.all(color: kLivinkeyBlack, width: 1.5)),
                  alignment: Alignment.center,
                  child: Text('${feed.unseenCount}', style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.w800)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
