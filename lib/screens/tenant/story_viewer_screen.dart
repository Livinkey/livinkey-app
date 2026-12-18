import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../../models/story.dart';
import '../../utils/constants.dart';

/// Full-screen story player (Instagram / WhatsApp style).
///  - segmented progress bar on top, one segment per story
///  - tap right / left to go forward / back, hold to pause, swipe down to close
///  - images and text auto-advance; videos play to their end (max 30 s)
///  - stories can be re-watched as long as they have not expired
class StoryViewerScreen extends StatefulWidget {
  final List<Story> stories;
  final int initialIndex;
  final void Function(Story story) onViewed;

  const StoryViewerScreen({
    super.key,
    required this.stories,
    required this.initialIndex,
    required this.onViewed,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _progress;
  late int _index;
  VideoPlayerController? _video;
  bool _paused = false;
  bool _loading = true;
  bool _failed = false;
  double _dragDy = 0;
  int _loadToken = 0;

  Story get _story => widget.stories[_index];

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.stories.length - 1);
    _progress = AnimationController(vsync: this, duration: const Duration(seconds: 6))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _next();
      });
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _progress.dispose();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final token = ++_loadToken;
    final story = _story;
    _progress.stop();
    _progress.value = 0;
    final old = _video;
    _video = null;
    old?.dispose();
    setState(() {
      _loading = true;
      _failed = false;
      _paused = false;
    });

    try {
      if (story.type == 'video' && story.mediaUrl != null) {
        final c = VideoPlayerController.networkUrl(Uri.parse(story.mediaUrl!));
        await c.initialize();
        if (!mounted || token != _loadToken) {
          c.dispose();
          return;
        }
        _video = c;
        final secs = c.value.duration.inMilliseconds / 1000.0;
        _progress.duration = Duration(milliseconds: ((secs <= 0 ? story.durationSec : secs.clamp(1.0, 30.0)) * 1000).round());
        await c.setLooping(false);
        await c.play();
      } else if (story.type == 'image' && story.mediaUrl != null) {
        await precacheImage(NetworkImage(story.mediaUrl!), context);
        if (!mounted || token != _loadToken) return;
        _progress.duration = Duration(seconds: story.durationSec);
      } else {
        _progress.duration = Duration(seconds: story.durationSec);
      }
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      _failed = true;
      _progress.duration = const Duration(seconds: 3);
    }

    if (!mounted || token != _loadToken) return;
    setState(() => _loading = false);
    widget.onViewed(story);
    _progress.forward();
  }

  void _next() {
    if (_index < widget.stories.length - 1) {
      _index++;
      _start();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _prev() {
    if (_progress.value > 0.12 || _index == 0) {
      _start(); // restart this one
    } else {
      _index--;
      _start();
    }
  }

  void _pause() {
    if (_paused) return;
    _paused = true;
    _progress.stop();
    _video?.pause();
    setState(() {});
  }

  void _resume() {
    if (!_paused) return;
    _paused = false;
    if (!_loading) {
      _progress.forward();
      _video?.play();
    }
    setState(() {});
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  TextStyle _textStyle(Story s, double width) {
    final size = width * s.textFraction;
    switch (s.font) {
      case 'classic':
        return GoogleFonts.sora(fontSize: size, fontWeight: FontWeight.w700, color: s.textColor, height: 1.2);
      case 'serif':
        return GoogleFonts.playfairDisplay(fontSize: size, fontWeight: FontWeight.w700, color: s.textColor, height: 1.2);
      case 'script':
        return GoogleFonts.pacifico(fontSize: size, color: s.textColor, height: 1.35);
      case 'bold':
        return GoogleFonts.bebasNeue(fontSize: size * 1.12, color: s.textColor, height: 1.1, letterSpacing: 1);
      case 'mono':
        return GoogleFonts.spaceMono(fontSize: size * 0.85, fontWeight: FontWeight.w700, color: s.textColor, height: 1.3);
      default:
        return GoogleFonts.inter(fontSize: size, fontWeight: FontWeight.w600, color: s.textColor, height: 1.25);
    }
  }

  Widget _content(Story s, double width) {
    if (_failed) {
      return const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
          SizedBox(height: 8),
          Text('This story could not be loaded', style: TextStyle(color: Colors.white70)),
        ]),
      );
    }
    switch (s.type) {
      case 'video':
        final v = _video;
        if (v == null || !v.value.isInitialized) return const SizedBox.shrink();
        return FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(width: v.value.size.width, height: v.value.size.height, child: VideoPlayer(v)),
        );
      case 'image':
        return Image.network(
          s.mediaUrl ?? '',
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)),
        );
      default:
        return Container(
          decoration: s.backgroundDecoration,
          padding: EdgeInsets.fromLTRB(28, MediaQuery.of(context).padding.top + 90, 28, MediaQuery.of(context).padding.bottom + 60),
          alignment: Alignment.center,
          // long text is scaled down to fit the screen instead of overflowing
          child: LayoutBuilder(
            builder: (context, c) => FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: c.maxWidth,
                child: Text(s.text ?? '', textAlign: s.textAlign, style: _textStyle(s, width)),
              ),
            ),
          ),
        );
    }
  }

  /// Image / video stories: the whole picture is always visible (never cropped), whatever its shape or the phone's
  /// screen. It sits between the header and the caption, letterboxed over a blurred copy of itself.
  /// Text stories and load errors use [_content].
  Widget _body(Story s, Size size, double topPad, double bottomPad) {
    if (_failed || (s.type != 'image' && s.type != 'video')) return _content(s, size.width);
    final caption = (s.caption ?? '').trim();
    return Stack(fit: StackFit.expand, children: [
      if (s.type == 'image' && (s.mediaUrl ?? '').isNotEmpty)
        RepaintBoundary(
          child: Stack(fit: StackFit.expand, children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28, tileMode: TileMode.clamp),
              child: Image.network(s.mediaUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
            const ColoredBox(color: Color(0x66000000)),
          ]),
        ),
      Column(children: [
        SizedBox(height: topPad + 66),
        Expanded(child: _media(s)),
        if (caption.isNotEmpty)
          Container(
            width: double.infinity,
            constraints: BoxConstraints(maxHeight: size.height * 0.32),
            padding: EdgeInsets.fromLTRB(22, 14, 22, bottomPad + 18),
            color: const Color(0x80000000),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: size.width - 44,
                child: Text(caption, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.35, fontWeight: FontWeight.w500)),
              ),
            ),
          )
        else
          SizedBox(height: bottomPad + 14),
      ]),
    ]);
  }

  Widget _media(Story s) {
    if (s.type == 'video') {
      final v = _video;
      if (v == null || !v.value.isInitialized) return const SizedBox.shrink();
      final ratio = v.value.aspectRatio > 0 ? v.value.aspectRatio : 9 / 16;
      return Center(child: AspectRatio(aspectRatio: ratio, child: VideoPlayer(v)));
    }
    return Image.network(
      s.mediaUrl ?? '',
      fit: BoxFit.contain,
      alignment: Alignment.center,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final s = _story;
    final topPad = MediaQuery.of(context).padding.top;
    final scale = (1 - (_dragDy / 900)).clamp(0.85, 1.0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          if (d.globalPosition.dx < size.width * 0.33) {
            _prev();
          } else {
            _next();
          }
        },
        onLongPressStart: (_) => _pause(),
        onLongPressEnd: (_) => _resume(),
        onLongPressCancel: _resume,
        onVerticalDragUpdate: (d) {
          if (d.delta.dy > 0 || _dragDy > 0) setState(() => _dragDy = (_dragDy + d.delta.dy).clamp(0, 600));
        },
        onVerticalDragEnd: (d) {
          if (_dragDy > 140 || (d.primaryVelocity ?? 0) > 700) {
            Navigator.of(context).maybePop();
          } else {
            setState(() => _dragDy = 0);
          }
        },
        child: Transform.translate(
          offset: Offset(0, _dragDy),
          child: Transform.scale(
            scale: scale,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_dragDy > 0 ? 18 : 0),
              child: Stack(fit: StackFit.expand, children: [
                Container(color: Colors.black),
                _body(s, size, topPad, MediaQuery.of(context).padding.bottom),
                // top + bottom scrims so white UI stays readable on any photo
                Positioned(
                  top: 0, left: 0, right: 0, height: topPad + 110,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x99000000), Color(0x00000000)]),
                    ),
                  ),
                ),
                if (_loading)
                  const Center(child: SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))),
                // progress segments
                Positioned(
                  top: topPad + 10, left: 10, right: 10,
                  child: Row(
                    children: List.generate(widget.stories.length, (i) {
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: SizedBox(
                              height: 3,
                              child: i < _index
                                  ? const ColoredBox(color: Colors.white)
                                  : i == _index
                                      ? AnimatedBuilder(
                                          animation: _progress,
                                          builder: (_, __) => LinearProgressIndicator(
                                            value: _progress.value,
                                            backgroundColor: Colors.white.withOpacity(0.35),
                                            valueColor: const AlwaysStoppedAnimation(Colors.white),
                                            minHeight: 3,
                                          ),
                                        )
                                      : ColoredBox(color: Colors.white.withOpacity(0.35)),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                // header
                Positioned(
                  top: topPad + 22, left: 14, right: 8,
                  child: Row(children: [
                    Container(
                      width: 36, height: 36,
                      padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Image.asset(kGeneralLogo, fit: BoxFit.contain),
                    ),
                    const SizedBox(width: 10),
                    const Text('Livinkey', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(width: 8),
                    Text(_ago(s.createdAt), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    const Spacer(),
                    if (_paused) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.pause_circle_outline, color: Colors.white70, size: 22)),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
