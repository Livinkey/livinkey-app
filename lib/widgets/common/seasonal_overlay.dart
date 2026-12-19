// lib/widgets/common/seasonal_overlay.dart
//
// Festive decoration drawn above the whole app, for every theme except "normal":
//  * falling / floating particles (snow, petals, sparkles, confetti, hearts, leaves, embers, colour powder, kites, lanterns),
//  * a decoration hanging from the top edge (bunting, marigold garland, string lights, lanterns, crescents, hearts),
//    drawn from the palette the server sends - or, for winter and christmas, the server-hosted garland / frost PNG,
//  * a one-time greeting chip.
// Everything ignores touches. One lightweight painter per layer; static when the phone has "reduce motion" on;
// the normal theme adds nothing to the widget tree at all.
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
  final double x, y, r, speed, sway, phase, drift, alpha, spin;
  final int color;
  const _Flake(this.x, this.y, this.r, this.speed, this.sway, this.phase, this.drift, this.alpha, this.spin, this.color);
}

// ---------------------------------------------------------------- unit shapes (built once, scaled when drawn)
final Path _heartPath = () {
  final p = Path();
  p.moveTo(0, 0.35);
  p.cubicTo(-1.1, -0.35, -0.55, -1.0, 0, -0.45);
  p.cubicTo(0.55, -1.0, 1.1, -0.35, 0, 0.35);
  p.close();
  return p;
}();

final Path _star4Path = () {
  final p = Path();
  p.moveTo(0, -1);
  p.quadraticBezierTo(0.12, -0.12, 1, 0);
  p.quadraticBezierTo(0.12, 0.12, 0, 1);
  p.quadraticBezierTo(-0.12, 0.12, -1, 0);
  p.quadraticBezierTo(-0.12, -0.12, 0, -1);
  p.close();
  return p;
}();

final Path _leafPath = () {
  final p = Path();
  p.moveTo(0, -1);
  p.quadraticBezierTo(0.9, -0.2, 0, 1);
  p.quadraticBezierTo(-0.9, -0.2, 0, -1);
  p.close();
  return p;
}();

final Path _kitePath = () {
  final p = Path();
  p.moveTo(0, -1);
  p.lineTo(0.62, 0);
  p.lineTo(0, 1.3);
  p.lineTo(-0.62, 0);
  p.close();
  return p;
}();

final Path _crescentPath = () {
  final outer = Path()..addOval(const Rect.fromLTRB(-1, -1, 1, 1));
  final cut = Path()..addOval(const Rect.fromLTRB(-0.55, -1.05, 1.35, 0.95));
  return Path.combine(PathOperation.difference, outer, cut);
}();

class _FestiveLayer extends StatefulWidget {
  final AppThemeConfig config;
  const _FestiveLayer({required this.config});

  @override
  State<_FestiveLayer> createState() => _FestiveLayerState();
}

class _FestiveLayerState extends State<_FestiveLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  List<_Flake> _flakes = const [];
  String _builtFor = '';

  @override
  void initState() {
    super.initState();
    // one loop = 26 s; every particle makes a whole number of laps/sways per loop, so the loop is seamless
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 26));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<_Flake> _make(int n, int colors, String type) {
    final rnd = math.Random(42);
    final big = type != 'snow';
    return List.generate(n, (i) {
      final size = rnd.nextDouble();
      return _Flake(
        rnd.nextDouble(),
        rnd.nextDouble(),
        big ? 4.5 + size * 5.5 : 1.1 + size * 2.4,
        (1 + rnd.nextInt(3)).toDouble(),
        (1 + rnd.nextInt(3)).toDouble(),
        rnd.nextDouble(),
        0.01 + rnd.nextDouble() * 0.025,
        0.5 + rnd.nextDouble() * 0.45,
        (rnd.nextBool() ? 1 : -1) * (1 + rnd.nextInt(3)).toDouble(),
        rnd.nextInt(math.max(1, colors)),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final def = cfg.def;
    final isNative = cfg.isChristmas || cfg.isWinter || def == null || def.native;
    final type = isNative ? 'snow' : def!.particleType;
    final colors = isNative
        ? <Color>[cfg.isChristmas ? const Color(0xFFFFFFFF) : const Color(0xFFE6F3FF)]
        : def!.particleColors;
    final n = cfg.snowflakes;
    final key = '${cfg.theme}|$n|$type';
    if (key != _builtFor) {
      _flakes = _make(n, colors.length, type);
      _builtFor = key;
    }
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final wantAnimation = !reduceMotion && (n > 0 || (!isNative && def!.decorType != 'none'));
    // start/stop after the frame so we never trigger animation listeners in the middle of a build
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
    final fixedT = reduceMotion ? 0.35 : null;

    return Stack(
      children: [
        if (n > 0)
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _ParticlePainter(_ctrl, _flakes, type, colors, fixedT)),
            ),
          ),
        if (isNative)
          _nativeStrip(cfg, stripH)
        else if (def!.decorType != 'none')
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: (topInset + (def.decorType == 'lanterns' || def.decorType == 'crescents' ? 52 : 30)).clamp(48.0, 92.0).toDouble(),
            child: RepaintBoundary(
              child: CustomPaint(painter: _DecorPainter(_ctrl, def.decorType, def.decorColors, fixedT)),
            ),
          ),
      ],
    );
  }

  /// winter / christmas: garland or frost strip hosted on our server (PNG), exactly as before
  Widget _nativeStrip(AppThemeConfig cfg, double stripH) {
    final url = cfg.isChristmas ? cfg.garlandUrl : cfg.frostUrl;
    if (url == null) return const SizedBox.shrink();
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: stripH,
      child: Image.network(
        url,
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
    );
  }
}

// ---------------------------------------------------------------- particles
class _ParticlePainter extends CustomPainter {
  final Animation<double> t;
  final List<_Flake> flakes;
  final String type;
  final List<Color> colors;
  final double? fixedT;
  _ParticlePainter(this.t, this.flakes, this.type, this.colors, this.fixedT) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final time = fixedT ?? t.value;
    final paint = Paint()..isAntiAlias = true;
    final rising = type == 'hearts' || type == 'embers' || type == 'lanterns';
    for (final f in flakes) {
      final lap = (f.y + time * f.speed) % 1.0;
      final y = (rising ? 1 - lap : lap) * (size.height + 24) - 12;
      final x = (f.x + math.sin((time * f.sway + f.phase) * 2 * math.pi) * f.drift) * size.width;
      final c = colors[f.color % colors.length];
      switch (type) {
        case 'petals':
          _petal(canvas, paint, x, y, f, c, time);
          break;
        case 'sparkle':
          _sparkle(canvas, paint, x, y, f, c, time);
          break;
        case 'confetti':
          _confetti(canvas, paint, x, y, f, c, time);
          break;
        case 'hearts':
          _shape(canvas, paint, _heartPath, x, y, f.r * 1.5, 0, c.withOpacity(f.alpha * 0.85));
          break;
        case 'leaves':
          _shape(canvas, paint, _leafPath, x, y, f.r * 1.4, (time * f.spin + f.phase) * 2 * math.pi, c.withOpacity(f.alpha));
          break;
        case 'embers':
          _ember(canvas, paint, x, y, f, c, time);
          break;
        case 'powder':
          paint.color = c.withOpacity(0.16 * f.alpha);
          canvas.drawCircle(Offset(x, y), f.r * 4.2, paint);
          paint.color = c.withOpacity(0.28 * f.alpha);
          canvas.drawCircle(Offset(x, y), f.r * 1.8, paint);
          break;
        case 'kites':
          _kite(canvas, paint, x, y, f, c, time);
          break;
        case 'lanterns':
          _lantern(canvas, paint, x, y, f, c, time);
          break;
        default: // snow
          paint.color = c.withOpacity(f.alpha);
          canvas.drawCircle(Offset(x, y), f.r, paint);
      }
    }
  }

  void _shape(Canvas canvas, Paint paint, Path path, double x, double y, double s, double angle, Color color) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    canvas.scale(s, s);
    paint.color = color;
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  void _petal(Canvas canvas, Paint paint, double x, double y, _Flake f, Color c, double time) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate((time * f.spin + f.phase) * 2 * math.pi);
    paint.color = c.withOpacity(f.alpha);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: f.r * 2.6, height: f.r * 1.5), paint);
    canvas.restore();
  }

  void _sparkle(Canvas canvas, Paint paint, double x, double y, _Flake f, Color c, double time) {
    final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin((time * f.sway * 3 + f.phase) * 2 * math.pi));
    _shape(canvas, paint, _star4Path, x, y, f.r * 1.5 * (0.6 + 0.4 * twinkle), 0, c.withOpacity(f.alpha * twinkle));
  }

  void _confetti(Canvas canvas, Paint paint, double x, double y, _Flake f, Color c, double time) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate((time * f.spin * 2 + f.phase) * 2 * math.pi);
    paint.color = c.withOpacity(f.alpha);
    final flip = math.cos((time * f.sway * 2 + f.phase) * 2 * math.pi).abs();
    canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: f.r * 1.8, height: f.r * 0.9 * (0.3 + 0.7 * flip)), paint);
    canvas.restore();
  }

  void _ember(Canvas canvas, Paint paint, double x, double y, _Flake f, Color c, double time) {
    final flick = 0.55 + 0.45 * math.sin((time * f.sway * 4 + f.phase) * 2 * math.pi);
    paint.color = c.withOpacity(0.22 * f.alpha * flick);
    canvas.drawCircle(Offset(x, y), f.r * 1.9, paint);
    paint.color = c.withOpacity(f.alpha * flick);
    canvas.drawCircle(Offset(x, y), f.r * 0.55, paint);
  }

  void _kite(Canvas canvas, Paint paint, double x, double y, _Flake f, Color c, double time) {
    final s = f.r * 2.4;
    final ang = math.sin((time * f.sway + f.phase) * 2 * math.pi) * 0.35;
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(ang);
    paint.color = c.withOpacity(0.92);
    canvas.save();
    canvas.scale(s, s);
    canvas.drawPath(_kitePath, paint);
    canvas.restore();
    paint
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawLine(Offset(0, -s), Offset(0, s * 1.3), paint);
    canvas.drawLine(Offset(-s * 0.62, 0), Offset(s * 0.62, 0), paint);
    final tail = Path()
      ..moveTo(0, s * 1.3)
      ..quadraticBezierTo(s * 0.5, s * 1.9, 0, s * 2.4)
      ..quadraticBezierTo(-s * 0.5, s * 2.9, 0, s * 3.4);
    canvas.drawPath(tail, paint);
    paint.style = PaintingStyle.fill;
    canvas.restore();
  }

  void _lantern(Canvas canvas, Paint paint, double x, double y, _Flake f, Color c, double time) {
    final flick = 0.8 + 0.2 * math.sin((time * f.sway * 3 + f.phase) * 2 * math.pi);
    paint.color = c.withOpacity(0.2 * flick);
    canvas.drawCircle(Offset(x, y), f.r * 3.2, paint);
    paint.color = c.withOpacity(0.85 * flick);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: f.r * 1.8, height: f.r * 2.4), Radius.circular(f.r * 0.6)), paint);
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter old) => old.flakes != flakes || old.type != type || old.colors != colors || old.fixedT != fixedT;
}

// ---------------------------------------------------------------- decoration hanging from the top edge
class _DecorPainter extends CustomPainter {
  final Animation<double> t;
  final String type;
  final List<Color> colors;
  final double? fixedT;
  _DecorPainter(this.t, this.type, this.colors, this.fixedT) : super(repaint: t);

  Color _c(int i) => colors[i % colors.length];

  @override
  void paint(Canvas canvas, Size size) {
    final time = fixedT ?? t.value;
    switch (type) {
      case 'lanterns':
        _hanging(canvas, size, time, lanterns: true);
        break;
      case 'crescents':
        _hanging(canvas, size, time, lanterns: false);
        break;
      default:
        _swags(canvas, size, time);
    }
  }

  /// Rope that sags between points; bunting flags, flowers, bulbs or hearts hang along it.
  void _swags(Canvas canvas, Size size, double time) {
    final swagW = size.width < 420 ? size.width / 4 : 105.0;
    final count = (size.width / swagW).ceil();
    final w = size.width / count;
    final sag = math.min(size.height * 0.34, 22.0);
    final rope = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = type == 'marigold' ? 2.2 : 1.3
      ..color = type == 'marigold' ? const Color(0xFF3E7D32) : const Color(0xFF3A3A3A);
    final fill = Paint()..isAntiAlias = true;
    var idx = 0;
    for (var s = 0; s < count; s++) {
      final x0 = s * w, x1 = x0 + w, y0 = 3.0;
      final p0 = Offset(x0, y0), p1 = Offset(x0 + w / 2, y0 + sag * 2), p2 = Offset(x1, y0);
      canvas.drawPath(Path()..moveTo(p0.dx, p0.dy)..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy), rope);
      const n = 5;
      for (var i = 0; i < n; i++) {
        final u = (i + 0.5) / n;
        final pos = Offset(
          (1 - u) * (1 - u) * p0.dx + 2 * (1 - u) * u * p1.dx + u * u * p2.dx,
          (1 - u) * (1 - u) * p0.dy + 2 * (1 - u) * u * p1.dy + u * u * p2.dy,
        );
        final tan = Offset(2 * (1 - u) * (p1.dx - p0.dx) + 2 * u * (p2.dx - p1.dx), 2 * (1 - u) * (p1.dy - p0.dy) + 2 * u * (p2.dy - p1.dy));
        final ang = math.atan2(tan.dy, tan.dx);
        final col = _c(idx);
        switch (type) {
          case 'lights':
            final tw = 0.65 + 0.35 * math.sin((time * 4 + idx * 0.7) * 2 * math.pi);
            fill.color = col.withOpacity(0.28 * tw);
            canvas.drawCircle(pos + const Offset(0, 6), 9, fill);
            fill.color = col.withOpacity(0.55 + 0.45 * tw);
            canvas.drawOval(Rect.fromCenter(center: pos + const Offset(0, 6), width: 6.5, height: 9), fill);
            fill.color = const Color(0xFF3A3A3A);
            canvas.drawRect(Rect.fromCenter(center: pos + const Offset(0, 0.5), width: 3, height: 2.6), fill);
            break;
          case 'marigold':
            canvas.save();
            canvas.translate(pos.dx, pos.dy + 4);
            for (var k = 0; k < 6; k++) {
              final a = k * math.pi / 3;
              fill.color = col.withOpacity(0.95);
              canvas.drawCircle(Offset(math.cos(a) * 3.6, math.sin(a) * 3.6), 3.4, fill);
            }
            fill.color = _c(idx + 1);
            canvas.drawCircle(Offset.zero, 2.8, fill);
            canvas.restore();
            break;
          case 'hearts':
            canvas.save();
            canvas.translate(pos.dx, pos.dy + 7);
            canvas.rotate(ang * 0.6);
            canvas.scale(7.5, 7.5);
            fill.color = col;
            canvas.drawPath(_heartPath, fill);
            canvas.restore();
            break;
          default: // bunting flag
            canvas.save();
            canvas.translate(pos.dx, pos.dy);
            canvas.rotate(ang);
            final flag = Path()
              ..moveTo(-7, 0)
              ..lineTo(7, 0)
              ..lineTo(0, 17)
              ..close();
            fill.color = col;
            canvas.drawPath(flag, fill);
            if (col.computeLuminance() > 0.85) {
              final edge = Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 0.8
                ..color = const Color(0x33000000);
              canvas.drawPath(flag, edge);
            }
            canvas.restore();
        }
        idx++;
      }
    }
  }

  /// Hanging strings with lanterns (Ramadan) or crescents and stars (Eid, Shivratri) that sway a little.
  void _hanging(Canvas canvas, Size size, double time, {required bool lanterns}) {
    final gap = size.width < 420 ? size.width / 5 : 90.0;
    final n = (size.width / gap).floor();
    final off = (size.width - (n - 1) * gap) / 2;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x99FFFFFF);
    final fill = Paint()..isAntiAlias = true;
    for (var i = 0; i < n; i++) {
      final x = off + i * gap;
      final len = (i.isEven ? size.height * 0.55 : size.height * 0.78);
      final sway = math.sin((time * 2 + i * 0.4) * 2 * math.pi) * 2.2;
      final bx = x + sway, by = len;
      canvas.drawLine(Offset(x, 0), Offset(bx, by - 8), line);
      final col = _c(i);
      if (lanterns) {
        fill.color = col.withOpacity(0.22);
        canvas.drawCircle(Offset(bx, by + 4), 15, fill);
        final body = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(bx, by + 4), width: 14, height: 20), const Radius.circular(5));
        fill.color = col.withOpacity(0.95);
        canvas.drawRRect(body, fill);
        fill.color = const Color(0x55FFFFFF);
        canvas.drawOval(Rect.fromCenter(center: Offset(bx, by + 4), width: 5, height: 14), fill);
        fill.color = const Color(0xFF3A3A3A);
        canvas.drawRect(Rect.fromCenter(center: Offset(bx, by - 7), width: 9, height: 3), fill);
        canvas.drawRect(Rect.fromCenter(center: Offset(bx, by + 15), width: 9, height: 3), fill);
      } else if (i.isEven) {
        canvas.save();
        canvas.translate(bx, by + 2);
        canvas.rotate(-0.5 + sway * 0.05);
        canvas.scale(9, 9);
        fill.color = col;
        canvas.drawPath(_crescentPath, fill);
        canvas.restore();
      } else {
        canvas.save();
        canvas.translate(bx, by + 2);
        canvas.scale(8, 8);
        fill.color = col;
        canvas.drawPath(_star4Path, fill);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DecorPainter old) => old.type != type || old.colors != colors || old.fixedT != fixedT;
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
    final key = '${cfg.theme}|${cfg.greeting}';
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
    final accent = cfg.accent;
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
                    border: Border.all(color: accent.withOpacity(0.75), width: 1),
                    boxShadow: [BoxShadow(color: accent.withOpacity(0.28), blurRadius: 18)],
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
