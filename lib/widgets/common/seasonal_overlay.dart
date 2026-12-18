// lib/widgets/common/seasonal_overlay.dart
//
// Festive decoration drawn above the whole app for the winter / christmas themes:
//  * falling snow (a single lightweight painter; static when the phone has "reduce motion" on),
//  * a garland / frost strip along the top edge (PNG loaded from our server, never bundled in the app),
//  * a one-time greeting chip.
// Everything ignores touches, and the normal theme adds nothing to the widget tree at all.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/theme_service.dart';

class SeasonalOverlay extends StatelessWidget {
  final Widget child;
  const SeasonalOverlay({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemeConfig>(
      valueListenable: ThemeService().config,
      child: child,
      builder: (context, cfg, child) {
        if (!cfg.isFestive) return child!;
        return Stack(
          children: [
            child!,
            Positioned.fill(
              child: IgnorePointer(child: _FestiveLayer(config: cfg)),
            ),
            Positioned.fill(child: _GreetingChip(config: cfg)),
          ],
        );
      },
    );
  }
}

class _Flake {
  final double x, y, r, speed, sway, phase, drift, alpha;
  const _Flake(this.x, this.y, this.r, this.speed, this.sway, this.phase, this.drift, this.alpha);
}

class _FestiveLayer extends StatefulWidget {
  final AppThemeConfig config;
  const _FestiveLayer({required this.config});

  @override
  State<_FestiveLayer> createState() => _FestiveLayerState();
}

class _FestiveLayerState extends State<_FestiveLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  List<_Flake> _flakes = const [];
  int _builtFor = -1;

  @override
  void initState() {
    super.initState();
    // one loop = 26 s; every flake makes a whole number of laps/sways per loop, so the loop is seamless
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 26));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<_Flake> _make(int n) {
    final rnd = math.Random(42);
    return List.generate(n, (i) {
      final size = rnd.nextDouble();
      return _Flake(
        rnd.nextDouble(),
        rnd.nextDouble(),
        1.1 + size * 2.4,
        (1 + rnd.nextInt(3)).toDouble(),
        (1 + rnd.nextInt(3)).toDouble(),
        rnd.nextDouble(),
        0.01 + rnd.nextDouble() * 0.025,
        0.45 + rnd.nextDouble() * 0.5,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final n = cfg.snowflakes;
    if (n != _builtFor) {
      _flakes = _make(n);
      _builtFor = n;
    }
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    // start/stop after the frame so we never trigger animation listeners in the middle of a build
    final wantAnimation = n > 0 && !reduceMotion;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (wantAnimation && !_ctrl.isAnimating) {
        _ctrl.repeat();
      } else if (!wantAnimation && _ctrl.isAnimating) {
        _ctrl.stop();
      }
    });

    final topInset = MediaQuery.maybeOf(context)?.padding.top ?? 24;
    final stripH = (topInset + 12).clamp(34.0, 52.0).toDouble();
    final christmas = cfg.theme == AppThemeId.christmas;
    final stripUrl = christmas ? cfg.garlandUrl : cfg.frostUrl;

    return Stack(
      children: [
        if (n > 0)
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _SnowPainter(_ctrl, _flakes, christmas ? const Color(0xFFFFFFFF) : const Color(0xFFE6F3FF), reduceMotion ? 0.35 : null),
              ),
            ),
          ),
        if (stripUrl != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: stripH,
            child: Image.network(
              stripUrl,
              repeat: ImageRepeat.repeatX,
              fit: BoxFit.fitHeight,
              alignment: Alignment.topLeft,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(), // offline: simply no strip
              frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
                opacity: frame == null ? 0 : 1,
                duration: const Duration(milliseconds: 400),
                child: child,
              ),
            ),
          ),
      ],
    );
  }
}

class _SnowPainter extends CustomPainter {
  final Animation<double> t;
  final List<_Flake> flakes;
  final Color color;
  final double? fixedT;
  _SnowPainter(this.t, this.flakes, this.color, this.fixedT) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final time = fixedT ?? t.value;
    final paint = Paint();
    for (final f in flakes) {
      final y = ((f.y + time * f.speed) % 1.0) * (size.height + 12) - 6;
      final x = (f.x + math.sin((time * f.sway + f.phase) * 2 * math.pi) * f.drift) * size.width;
      paint.color = color.withOpacity(f.alpha);
      canvas.drawCircle(Offset(x, y), f.r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter old) => old.flakes != flakes || old.color != color || old.fixedT != fixedT;
}

/// Shows the greeting once per theme change (not on every app start), then slides away.
class _GreetingChip extends StatefulWidget {
  final AppThemeConfig config;
  const _GreetingChip({required this.config});

  @override
  State<_GreetingChip> createState() => _GreetingChipState();
}

class _GreetingChipState extends State<_GreetingChip> {
  static const String _seenKey = 'lk_theme_greeting_seen';
  bool _visible = false;
  String? _shownFor;

  @override
  void initState() {
    super.initState();
    _maybeShow();
  }

  @override
  void didUpdateWidget(covariant _GreetingChip old) {
    super.didUpdateWidget(old);
    if (old.config.version != widget.config.version) _maybeShow();
  }

  Future<void> _maybeShow() async {
    final cfg = widget.config;
    final key = '${cfg.theme.name}|${cfg.greeting}';
    if (cfg.greeting.isEmpty || _shownFor == key) return;
    _shownFor = key;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_seenKey) == key) return;
      await prefs.setString(_seenKey, key);
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() => _visible = true);
    await Future<void>.delayed(const Duration(seconds: 5));
    if (!mounted) return;
    setState(() => _visible = false);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    if (cfg.greeting.isEmpty) return const SizedBox.shrink();
    final top = (MediaQuery.maybeOf(context)?.padding.top ?? 24) + 14;
    final christmas = cfg.theme == AppThemeId.christmas;
    final accent = christmas ? const Color(0xFFE5484D) : const Color(0xFF7CC8F2);
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(top: top, left: 20, right: 20),
          child: AnimatedSlide(
            offset: _visible ? Offset.zero : const Offset(0, -1.6),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutBack,
            child: AnimatedOpacity(
              opacity: _visible ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xEE111111),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: accent.withOpacity(0.7), width: 1),
                    boxShadow: [BoxShadow(color: accent.withOpacity(0.25), blurRadius: 18)],
                  ),
                  child: Text(
                    cfg.greeting,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600, decoration: TextDecoration.none),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
