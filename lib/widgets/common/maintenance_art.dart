// lib/widgets/common/maintenance_art.dart
//
// The animated night-shift crew, ported one-to-one from the admin panel (frontend/assets/js/maint-scene.js).
// Same coordinates, colours, key frames and timings. If you change one, change the other.
import 'dart:math' as math;
import 'package:flutter/material.dart';

const Color _ink = Color(0xFF0B120D), _skin = Color(0xFFD9A074), _skin2 = Color(0xFFA86F4A);
const Color _pants = Color(0xFF3D5A80), _pants2 = Color(0xFF2C4361), _shirt = Color(0xFFE8EDE6);
const Color _vest = Color(0xFF92C24A), _vest2 = Color(0xFFF28C28), _hat = Color(0xFFFFC93C);
const Color _boot = Color(0xFF2A1F18), _wood = Color(0xFFA8713F), _steel = Color(0xFFC3CCD4);
const List<Color> _soil = [Color(0xFF8A5A33), Color(0xFF6E4526), Color(0xFFA8713F)];

final math.Random _rnd = math.Random();

// ------------------------------------------------------------------ drawing helpers
Paint _fill(Color c) => Paint()..color = c;

Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _poly(Canvas c, List<Offset> pts, Color color, double width) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (final o in pts.skip(1)) {
    p.lineTo(o.dx, o.dy);
  }
  c.drawPath(p, _stroke(color, width));
}

/// Straight segments "x1 y1 x2 y2".
void _segments(Canvas c, List<List<double>> segs, Color color, double width) {
  for (final s in segs) {
    c.drawLine(Offset(s[0], s[1]), Offset(s[2], s[3]), _stroke(color, width));
  }
}

Path _closed(List<double> xy) {
  final p = Path()..moveTo(xy[0], xy[1]);
  for (var i = 2; i < xy.length; i += 2) {
    p.lineTo(xy[i], xy[i + 1]);
  }
  return p..close();
}

void _rect(Canvas c, double x, double y, double w, double h, Color color, [double r = 0]) {
  final rect = Rect.fromLTWH(x, y, w, h);
  if (r == 0) {
    c.drawRect(rect, _fill(color));
  } else {
    c.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)), _fill(color));
  }
}

void _rectStroke(Canvas c, double x, double y, double w, double h, double r, Color color, double width) {
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), _stroke(color, width));
}

void _circle(Canvas c, double x, double y, double r, Color color) => c.drawCircle(Offset(x, y), r, _fill(color));

void _ellipse(Canvas c, double cx, double cy, double rx, double ry, Paint p) =>
    c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2), p);

double _lerp(double a, double b, double t) => a + (b - a) * t;
double _ease(double t) => t * t * (3 - 2 * t);

/// Value at phase p (0..1) along [phase, ...values] key frames.
List<double> _key(List<List<double>> frames, double p) {
  var i = 0;
  while (i < frames.length - 2 && p >= frames[i + 1][0]) {
    i++;
  }
  final a = frames[i], b = frames[i + 1];
  final t = _ease(math.min(1.0, math.max(0.0, (p - a[0]) / (b[0] - a[0]))));
  return [for (var j = 1; j < a.length; j++) _lerp(a[j], b[j], t)];
}

/// Middle joint of a two-bone limb from a to b. `bend` = which side it folds to.
Offset _joint(Offset a, Offset b, double l1, double l2, double bend) {
  final dx = b.dx - a.dx, dy = b.dy - a.dy;
  var len = math.sqrt(dx * dx + dy * dy);
  if (len == 0) len = 0.01;
  final d = math.max((l1 - l2).abs() + 0.01, math.min(l1 + l2 - 0.01, len));
  final ang = math.atan2(dy, dx) + bend * math.acos((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d));
  return Offset(a.dx + math.cos(ang) * l1, a.dy + math.sin(ang) * l1);
}

bool _crossed(double prev, double now, double at) =>
    prev < now ? (prev < at && now >= at) : (prev < at || now >= at);

// ------------------------------------------------------------------ flying bits (soil, sawdust, sparks, dust)
class _Bit {
  double x, y, vx, vy, t;
  final double r, gravity, floor;
  final Color color;
  _Bit(this.x, this.y, this.vx, this.vy, this.t, this.r, this.gravity, this.floor, this.color);
}

class MxParticles {
  final List<_Bit> _pool = [];

  void burst(double x, double y, int n,
      {required List<Color> colors,
      required double vx,
      required double vy,
      double spread = 50,
      double size = 3.4,
      double life = 0.9,
      double gravity = 420,
      double floor = 4}) {
    for (var i = 0; i < n; i++) {
      if (_pool.length > 140) return;
      _pool.add(_Bit(
        x,
        y,
        vx + (_rnd.nextDouble() - 0.5) * spread * 2,
        vy + (_rnd.nextDouble() - 0.5) * spread * 2,
        life * (0.7 + _rnd.nextDouble() * 0.5),
        size * (0.5 + _rnd.nextDouble() * 0.8),
        gravity,
        floor,
        colors[i % colors.length],
      ));
    }
  }

  void step(double dt) {
    for (var i = _pool.length - 1; i >= 0; i--) {
      final p = _pool[i];
      p.t -= dt;
      p.vy += p.gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (p.y > p.floor) {
        p.y = p.floor;
        p.vx *= 0.6;
        p.vy = 0;
      }
      if (p.t <= 0) _pool.removeAt(i);
    }
  }

  void paint(Canvas c) {
    for (final p in _pool) {
      _circle(c, p.x, p.y, p.r, p.color.withOpacity((p.t * 2.5).clamp(0.0, 1.0)));
    }
  }
}

// ------------------------------------------------------------------ a worker, drawn facing right, ground at y = 0
class _Worker {
  final Color vest, skin;
  _Worker({this.vest = _vest, this.skin = _skin});

  Offset hip = Offset.zero;
  double lean = 0;
  List<Offset> feet = const [Offset.zero, Offset.zero];
  List<Offset> hands = const [Offset.zero, Offset.zero];
  bool happy = false;

  void pose(Offset hip, double lean, List<Offset> feet, List<Offset> hands, bool happy) {
    this.hip = hip;
    this.lean = lean;
    this.feet = feet;
    this.hands = hands;
    this.happy = happy;
  }

  void _limb(Canvas c, Offset a, Offset b, double l1, double l2, double bend, Color color, double width) =>
      _poly(c, [a, _joint(a, b, l1, l2, bend), b], color, width);

  void paint(Canvas c, [void Function(Canvas)? tool]) {
    final s = math.sin(lean), co = math.cos(lean);
    final neck = Offset(hip.dx + s * 46, hip.dy - co * 46);
    final sh = Offset(hip.dx + s * 38, hip.dy - co * 38);

    _limb(c, sh, hands[0], 29, 29, 1, skin == _skin ? _skin2 : const Color(0xFF8A5636), 9);
    _limb(c, hip, feet[0], 33, 33, -1, _pants2, 13);
    _poly(c, [feet[0] + const Offset(-2, 0), feet[0] + const Offset(11, 0)], _boot, 10);
    _poly(c, [hip, sh], _shirt, 30);
    _poly(c, [hip, sh], vest, 27);
    final mx = _lerp(hip.dx, sh.dx, 0.3), my = _lerp(hip.dy, sh.dy, 0.3);
    _poly(c, [Offset(mx - co * 12, my - s * 12), Offset(mx + co * 12, my + s * 12)], const Color(0xFFF4FFD9), 4);
    _limb(c, hip, feet[1], 33, 33, -1, _pants, 13);
    _poly(c, [feet[1] + const Offset(-2, 0), feet[1] + const Offset(11, 0)], _boot, 10);

    c.save();
    c.translate(neck.dx + s * 10, neck.dy - co * 10);
    c.rotate(lean * 28 * math.pi / 180);
    _rect(c, -4, 6, 9, 10, skin);
    _circle(c, 0, 0, 13, skin);
    _circle(c, 6, -1, 1.8, _ink);
    final mouth = Path();
    if (happy) {
      mouth
        ..moveTo(3, 5)
        ..relativeQuadraticBezierTo(5, 5, 9, 0);
    } else {
      mouth
        ..moveTo(4, 6)
        ..relativeLineTo(6, 0);
    }
    c.drawPath(mouth, _stroke(_ink, 1.6));
    c.drawPath(
        Path()
          ..moveTo(-15, -4)
          ..quadraticBezierTo(-14, -21, 1, -21)
          ..quadraticBezierTo(15, -20, 15, -4)
          ..close(),
        _fill(_hat));
    _rect(c, -17, -6, 37, 5, _hat, 2.5);
    _rect(c, -2, -22, 7, 15, const Color(0xFFFFDF7E), 3);
    c.restore();

    tool?.call(c);
    _limb(c, sh, hands[1], 29, 29, 1, skin, 9);
    _circle(c, hands[0].dx, hands[0].dy, 5.5, const Color(0xFFF4B63F));
    _circle(c, hands[1].dx, hands[1].dy, 5.5, const Color(0xFFF4B63F));
  }
}

// ------------------------------------------------------------------ the four work stations
abstract class MxStation {
  String get name;
  List<String> get says;
  double get period;
  void step(double p, double dt, bool happy);
  void paint(Canvas c);
}

class _Digger extends MxStation {
  @override
  final String name = 'Digger';
  @override
  final List<String> says = const ['Almost at the bottom of it!', 'One more scoop.', 'Found a loose cable. Fixed!'];
  @override
  final double period = 1.9;

  final _Worker _w = _Worker();
  final MxParticles _bits = MxParticles();
  // phase, blade x, blade y, shaft angle (deg), lean (rad)
  static const List<List<double>> _f = [
    [0, 46, -26, 48, 0.35],
    [0.22, 66, -2, 55, 0.62],
    [0.36, 72, -6, 30, 0.58],
    [0.6, 80, -66, -12, 0.18],
    [0.7, 88, -82, -38, 0.08],
    [1, 46, -26, 48, 0.35],
  ];
  double _prev = 0, _heap = 14, _bx = 46, _by = -26, _deg = 48, _p = 0;

  @override
  void step(double p, double dt, bool happy) {
    final k = _key(_f, p);
    _bx = k[0];
    _by = k[1];
    _deg = k[2];
    final lean = k[3], a = _deg * math.pi / 180, ux = math.cos(a), uy = math.sin(a);
    Offset at(double d) => Offset(_bx - ux * d, _by - uy * d);
    _w.pose(Offset(-22, -58 + lean * 8), lean, const [Offset(-46, 0), Offset(-4, 0)], [at(62), at(30)], happy);
    if (_crossed(_prev, p, 0.22)) _bits.burst(72, -2, 6, colors: _soil, vx: -10, vy: -90, size: 2.6);
    if (_crossed(_prev, p, 0.68)) {
      _bits.burst(_bx + 14, _by - 6, 16, colors: _soil, vx: 100, vy: -110, spread: 35, floor: -_heap * 0.7);
      _heap += 2.2;
      if (_heap > 40) _heap = 14;
    }
    _prev = p;
    _p = p;
    _bits.step(dt);
  }

  @override
  void paint(Canvas c) {
    _ellipse(c, 72, 4, 46, 9, _fill(const Color(0xFF1C120B)));
    c.drawPath(
        Path()
          ..moveTo(96, 4)
          ..quadraticBezierTo(128, -_heap * 1.9, 164, 4)
          ..close(),
        _fill(const Color(0xFF7A4D2B)));
    _w.paint(c, (c) {
      final a = _deg * math.pi / 180, ux = math.cos(a), uy = math.sin(a);
      final end = Offset(_bx - ux * 68, _by - uy * 68);
      _poly(c, [end, Offset(_bx, _by)], _wood, 7);
      _poly(c, [Offset(end.dx - uy * 7, end.dy + ux * 7), Offset(end.dx + uy * 7, end.dy - ux * 7)], _wood, 6);
      c.save();
      c.translate(_bx, _by);
      c.rotate(a);
      final blade = Path()
        ..moveTo(-2, -11)
        ..lineTo(22, -9)
        ..quadraticBezierTo(34, 0, 22, 9)
        ..lineTo(-2, 11)
        ..close();
      c.drawPath(blade, _fill(_steel));
      c.drawPath(blade, _stroke(const Color(0xFF7D8A94), 1.5));
      if (_p > 0.3 && _p < 0.68) {
        c.drawPath(
            Path()
              ..moveTo(2, -8)
              ..quadraticBezierTo(14, -24, 26, -7)
              ..close(),
            _fill(const Color(0xFF7A4D2B)));
      }
      c.restore();
    });
    _bits.paint(c);
  }
}

class _Sawyers extends MxStation {
  @override
  final String name = 'Sawing team';
  @override
  final List<String> says = const ['Push… and pull!', 'Measured twice, cutting once.', 'Teamwork!'];
  @override
  final double period = 1.3;

  final _Worker _left = _Worker();
  final _Worker _right = _Worker(vest: _vest2, skin: _skin2);
  final MxParticles _bits = MxParticles();
  double _timer = 0, _depth = 0, _x = 0, _y = -68;

  @override
  void step(double p, double dt, bool happy) {
    final x = math.sin(p * math.pi * 2) * 17;
    _depth = (_depth + dt * 1.6) % 14;
    final y = -68 + _depth;
    _x = x;
    _y = y;
    const feet = [Offset(-22, 0), Offset(16, 0)];
    _left.pose(Offset(x * 0.35, -58), 0.34 + x * 0.008, feet, [Offset(92 + x - 55, y - 8), Offset(92 + x - 55, y + 4)], happy);
    _right.pose(Offset(-x * 0.35, -58), 0.34 - x * 0.008, feet, [Offset(92 - x - 55, y - 8), Offset(92 - x - 55, y + 4)], happy);
    _timer += dt;
    if (_timer > 0.09) {
      _timer = 0;
      _bits.burst((_rnd.nextDouble() - 0.5) * 20, -52, 2,
          colors: const [Color(0xFFE8C58C), Color(0xFFD9A76A)], vx: x * 3, vy: 10, spread: 25, size: 2.2, life: 0.7);
    }
    _bits.step(dt);
  }

  @override
  void paint(Canvas c) {
    _segments(c, const [
      [-36, 0, -12, -40],
      [-12, 0, -36, -40],
      [12, 0, 36, -40],
      [36, 0, 12, -40],
    ], const Color(0xFF6B4527), 8);
    _rect(c, -48, -60, 96, 24, _wood, 12);
    _ellipse(c, 48, -48, 7, 12, _fill(const Color(0xFFD9A76A)));
    _ellipse(c, 48, -48, 3, 6, _stroke(_wood, 1.5));
    c.save();
    c.translate(-92, 0);
    _left.paint(c);
    c.restore();
    c.save();
    c.translate(92, 0);
    c.scale(-1, 1);
    _right.paint(c);
    c.restore();

    c.save();
    c.translate(_x, _y);
    final saw = Path()
      ..moveTo(-52, -6)
      ..lineTo(52, -6)
      ..lineTo(52, 6);
    for (var i = 0; i < 13; i++) {
      saw
        ..lineTo(48 - i * 8.0, 12)
        ..lineTo(44 - i * 8.0, 6);
    }
    saw.close();
    c.drawPath(saw, _fill(_steel));
    c.drawPath(saw, _stroke(const Color(0xFF7D8A94), 1.2));
    _segments(c, const [
      [-55, -16, -55, 10],
      [55, -16, 55, 10],
    ], const Color(0xFFC2412D), 7);
    c.restore();
    _bits.paint(c);
  }
}

class _Breaker extends MxStation {
  @override
  final String name = 'Rock breaker';
  @override
  final List<String> says = const ['Tough one, this.', 'That bug never stood a chance.', 'Stand back!'];
  @override
  final double period = 1.45;

  final _Worker _w = _Worker(vest: _vest2);
  final MxParticles _bits = MxParticles();
  // phase, hand x, hand y, handle angle (deg), lean
  static const List<List<double>> _f = [
    [0, 16, -62, 24, 0.55],
    [0.45, -6, -128, -118, -0.05],
    [0.56, -10, -130, -128, -0.1],
    [0.72, 18, -60, 24, 0.58],
    [1, 16, -62, 24, 0.55],
  ];
  double _prev = 0, _shake = 0, _jitter = 0, _hx = 16, _hy = -62, _deg = 24;

  @override
  void step(double p, double dt, bool happy) {
    final k = _key(_f, p);
    _hx = k[0];
    _hy = k[1];
    _deg = k[2];
    final lean = k[3], a = _deg * math.pi / 180, ux = math.cos(a), uy = math.sin(a);
    _w.pose(Offset(-16, -58 + math.max(0, lean) * 8), lean, const [Offset(-40, 0), Offset(4, 0)],
        [Offset(_hx, _hy), Offset(_hx + ux * 14, _hy + uy * 14)], happy);
    if (_crossed(_prev, p, 0.72)) {
      _shake = 0.18;
      _bits.burst(64, -36, 12,
          colors: const [Color(0xFFFFD95A), Color(0xFFFF9F43), Color(0xFFFFF3C4)], vx: 10, vy: -130, spread: 110, size: 2.2, life: 0.55);
      _bits.burst(70, -20, 5, colors: const [Color(0xFF96A1A8), Color(0xFF77828A)], vx: 60, vy: -70, size: 3.4);
    }
    _prev = p;
    _shake = math.max(0, _shake - dt);
    _jitter = _shake > 0 ? (_rnd.nextDouble() - 0.5) * 4 : 0;
    _bits.step(dt);
  }

  @override
  void paint(Canvas c) {
    c.save();
    c.translate(_jitter, 0);
    c.drawPath(_closed([34, 3, 44, -26, 68, -36, 96, -24, 106, 3]), _fill(const Color(0xFF77828A)));
    c.drawPath(_closed([44, -26, 68, -36, 64, -14]), _fill(const Color(0xFF96A1A8)));
    _poly(c, const [Offset(68, -36), Offset(72, -20), Offset(64, -10), Offset(70, 2)], const Color(0xFF4A5258), 2);
    c.restore();
    c.drawPath(_closed([108, 3, 116, -10, 128, -6, 132, 3]), _fill(const Color(0xFF667178)));
    _w.paint(c, (c) {
      final a = _deg * math.pi / 180, ux = math.cos(a), uy = math.sin(a);
      final tip = Offset(_hx + ux * 50, _hy + uy * 50);
      _poly(c, [Offset(_hx - ux * 6, _hy - uy * 6), tip], _wood, 7);
      c.drawPath(
          Path()
            ..moveTo(tip.dx - uy * 24 - ux * 8, tip.dy + ux * 24 - uy * 8)
            ..quadraticBezierTo(tip.dx + ux * 7, tip.dy + uy * 7, tip.dx + uy * 24 - ux * 8, tip.dy - ux * 24 - uy * 8),
          _stroke(const Color(0xFFAAB4BC), 8));
    });
    _bits.paint(c);
  }
}

class _Fixer extends MxStation {
  @override
  final String name = 'Mechanic';
  @override
  final List<String> says = const ['Tightening the last bolts.', 'Gears are turning nicely.', 'Good as new, soon.'];
  @override
  final double period = 1.1;

  final _Worker _w = _Worker(skin: _skin2);
  double _spin = 0, _blink = 0;
  Offset _h = const Offset(36, -82);

  static const Offset _nut = Offset(70, -82);

  @override
  void step(double p, double dt, bool happy) {
    final turn = math.sin(p * math.pi * 2) * 0.55;
    final a = math.pi - 0.15 + turn;
    final h = Offset(_nut.dx + math.cos(a) * 34, _nut.dy + math.sin(a) * 34);
    _h = h;
    _w.pose(const Offset(-4, -58), 0.2 + turn * 0.12, const [Offset(-22, 0), Offset(10, 0)],
        [Offset(h.dx - 2, h.dy + 3), Offset(_lerp(h.dx, _nut.dx, 0.3), _lerp(h.dy, _nut.dy, 0.3))], happy);
    _spin += dt * (happy ? 140 : 55);
    _blink += dt * 3;
  }

  void _gear(Canvas c, double cx, double cy, double r, int teeth, Color color, double deg) {
    c.save();
    c.translate(cx, cy);
    c.rotate(deg * math.pi / 180);
    final d = Path();
    for (var i = 0; i < teeth * 4; i++) {
      final a = i / (teeth * 4) * math.pi * 2, rr = (i % 4 < 2) ? r + 5 : r - 1;
      final x = math.cos(a) * rr, y = math.sin(a) * rr;
      if (i == 0) {
        d.moveTo(x, y);
      } else {
        d.lineTo(x, y);
      }
    }
    d.close();
    c.drawPath(d, _fill(color));
    _circle(c, 0, 0, r * 0.38, const Color(0xFF33434C));
    _poly(c, [Offset(-r * 0.75, 0), Offset(r * 0.75, 0)], const Color(0xFF33434C), 3);
    c.restore();
  }

  @override
  void paint(Canvas c) {
    _rect(c, 32, -148, 92, 150, const Color(0xFF33434C), 8);
    _rectStroke(c, 32, -148, 92, 150, 8, const Color(0xFF5B717D), 3);
    for (var i = 0; i < 5; i++) {
      _circle(c, 50 + i * 14.0, -132, 4, _vest.withOpacity(_blink.floor() % 5 == i ? 1 : 0.25));
    }
    _gear(c, 70, -82, 22, 10, _hat, _spin);
    _gear(c, 102, -56, 13, 7, _steel, -_spin * 1.7 + 8);
    _gear(c, 100, -104, 9, 6, _vest2, -_spin * 2.4);
    _segments(c, const [
      [46, -28, 112, -28],
      [46, -18, 112, -18],
      [46, -8, 90, -8],
    ], const Color(0xFF1E2A30), 3);
    _rect(c, -84, -18, 36, 20, const Color(0xFFC2412D), 3);
    _poly(c, const [Offset(-74, -18), Offset(-74, -25), Offset(-58, -25), Offset(-58, -18)], const Color(0xFF8E2C1D), 3);
    _w.paint(c, (c) {
      _poly(c, [_h, _nut], _steel, 7);
      c.drawPath(
          Path()
            ..moveTo(_nut.dx - 7, _nut.dy - 7)
            ..quadraticBezierTo(_nut.dx + 9, _nut.dy, _nut.dx - 7, _nut.dy + 7),
          _stroke(_steel, 5));
    });
  }
}

class _CrewMember {
  final MxStation station;
  double phase;
  double talk = 0, happy = 0;
  int line = 0;
  String words = '';
  _CrewMember(this.station, this.phase);
}

// ------------------------------------------------------------------ the whole animation: state + clock
class MaintenanceSceneModel extends ChangeNotifier {
  final List<_CrewMember> _crew = [
    _CrewMember(_Digger(), 0),
    _CrewMember(_Sawyers(), 0.23),
    _CrewMember(_Breaker(), 0.46),
    _CrewMember(_Fixer(), 0.69),
  ];
  final MxParticles _dust = MxParticles();
  double clock = 0;
  double _boost = 0;
  int cheers = 0;
  bool paused = false;

  void advance(double dt) {
    final rate = _boost > 0 ? 2.1 : 1.0;
    _boost = math.max(0, _boost - dt);
    clock += dt;
    for (final m in _crew) {
      m.phase = (m.phase + dt * rate / m.station.period) % 1;
      m.happy = math.max(0, m.happy - dt);
      m.talk = math.max(0, m.talk - dt);
      m.station.step(m.phase, dt * rate, m.happy > 0 || _boost > 0);
    }
    _dust.step(dt);
    notifyListeners();
  }

  void _say(_CrewMember m, String words) {
    m.words = words;
    m.talk = 2.6;
    m.happy = 2.6;
  }

  /// Returns the line for the status text under the buttons.
  String cheer() {
    cheers++;
    _boost = 3.5;
    const lines = ['Thanks!', 'On it!', 'Full speed!', 'You got it!'];
    for (var i = 0; i < _crew.length; i++) {
      _say(_crew[i], lines[(i + cheers) % 4]);
    }
    notifyListeners();
    return cheers == 1 ? 'The crew heard you and picked up the pace.' : 'Crew cheered $cheers times. They love it.';
  }

  List<String> get crewNames => [for (final m in _crew) m.station.name];

  String hello(int i) {
    final m = _crew[i];
    final words = m.station.says[m.line++ % m.station.says.length];
    _say(m, words);
    notifyListeners();
    return '${m.station.name}: “$words”';
  }

  /// A tap inside the drawing. A tap on a worker says hello, anywhere else throws up some dust.
  String? tap(Offset local, Size size) {
    final v = MxViewport.of(size);
    final at = (local - v.origin) / v.scale;
    for (var i = _crew.length - 1; i >= 0; i--) {
      final s = v.spots[i];
      if (Rect.fromLTWH(s.dx - 110, s.dy - 160, 250, 170).contains(at)) return hello(i);
    }
    _dust.burst(at.dx, at.dy, 14,
        colors: const [Color(0xFFFFC93C), Color(0xFF92C24A), Color(0xFFF28C28), Color(0xFFFFFFFF)],
        vx: 0,
        vy: -120,
        spread: 90,
        floor: 600);
    notifyListeners();
    return null;
  }
}

/// Maps the SVG viewBox into the widget (preserveAspectRatio="xMidYMax meet").
/// Wide screens: one row of workers. Phones: two rows of two, so they stay large.
class MxViewport {
  final bool narrow;
  final double width, height, horizon, scale;
  final Offset origin;
  MxViewport._(this.narrow, this.width, this.height, this.horizon, this.scale, this.origin);

  factory MxViewport.of(Size size) {
    // The stage spans the whole screen width, so its width decides the layout (same 720 break as the panel).
    final narrow = size.width < 720;
    final w = narrow ? 600.0 : 1200.0, h = narrow ? 560.0 : 340.0;
    final boxH = narrow ? size.height : math.min(size.height, 460.0);
    final s = math.min(size.width / w, boxH / h);
    return MxViewport._(narrow, w, h, narrow ? 250 : 262, s, Offset((size.width - w * s) / 2, size.height - h * s));
  }

  List<Offset> get spots => narrow
      ? const [Offset(120, 320), Offset(440, 320), Offset(130, 520), Offset(430, 520)]
      : const [Offset(130, 300), Offset(445, 300), Offset(760, 300), Offset(1040, 300)];
}

class MaintenancePainter extends CustomPainter {
  final MaintenanceSceneModel model;
  MaintenancePainter(this.model) : super(repaint: model);

  @override
  bool shouldRepaint(MaintenancePainter old) => old.model != model;

  @override
  void paint(Canvas c, Size size) {
    if (size.isEmpty) return;
    final v = MxViewport.of(size);
    c.save();
    // Stars, ground and buildings spill past the viewBox sideways, but never above the stage.
    c.clipRect(Offset.zero & size);
    c.translate(v.origin.dx, v.origin.dy);
    c.scale(v.scale);
    _sky(c, v.width, v.horizon);
    _earth(c, v.narrow, v.width);
    for (var i = 0; i < model._crew.length; i++) {
      final m = model._crew[i];
      c.save();
      c.translate(v.spots[i].dx, v.spots[i].dy);
      m.station.paint(c);
      if (m.talk > 0) _bubble(c, m.words);
      c.restore();
    }
    model._dust.paint(c);
    c.restore();
  }

  void _bubble(Canvas c, String words) {
    final tp = TextPainter(
      text: TextSpan(text: words, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF14210F))),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = [90.0, words.length * 7.6 + 24, tp.width + 20].reduce(math.max);
    _rect(c, -w / 2, -200, w, 30, Colors.white, 15);
    c.drawPath(_closed([-7, -171, 0, -160, 7, -171]), _fill(Colors.white));
    tp.paint(c, Offset(-tp.width / 2, -185 - tp.height / 2));
    tp.dispose();
  }

  void _sky(Canvas c, double width, double horizon) {
    final t = model.clock;
    // stars: opacity 1 -> .2 -> 1 every 3 s, staggered
    for (var i = 0; i < 110; i++) {
      final local = t - (i % 9) * 0.35;
      var opacity = 1.0;
      if (local > 0) {
        final phase = (local % 3) / 3;
        final k = Curves.easeInOut.transform(phase < 0.5 ? phase * 2 : (1 - phase) * 2);
        opacity = 1 - 0.8 * k;
      }
      _circle(c, ((i * 137.5) % (width + 800)) - 400, 8 + (i * 61.8) % (horizon * 0.55), i % 7 != 0 ? 1.1 : 1.9,
          const Color(0xFFDFEEE4).withOpacity(opacity));
    }
    _circle(c, width - 90, 56, 48, const Color(0xFFFFF3C4).withOpacity(0.08));
    _circle(c, width - 90, 56, 25, const Color(0xFFFFF0BD));
    // clouds drifting from -260 to 1320 every 70 s
    for (final cloud in const [
      [40.0, 0.14, 0.0],
      [96.0, 0.09, 38.0],
    ]) {
      final dx = -260 + ((t + cloud[2]) % 70) / 70 * 1580;
      c.save();
      c.translate(dx, 0);
      final y = cloud[0];
      c.drawPath(
          Path()
            ..moveTo(0, y)
            ..relativeQuadraticBezierTo(10, -22, 36, -14)
            ..relativeQuadraticBezierTo(14, -24, 44, -10)
            ..relativeQuadraticBezierTo(28, -6, 32, 18)
            ..relativeQuadraticBezierTo(22, 2, 20, 14)
            ..relativeLineTo(-134, 0)
            ..relativeQuadraticBezierTo(-12, -2, 2, -8)
            ..close(),
          _fill(const Color(0xFFCFE3D6).withOpacity(cloud[1])));
      c.restore();
    }
    // buildings with lit windows
    var i = 0;
    for (var x = -478.0; x < width + 400; x += 78, i++) {
      final h = 54.0 + ((i * 47) % 86), top = horizon - h;
      _rect(c, x, top, 66, h, i % 2 != 0 ? const Color(0xFF12261D) : const Color(0xFF0F2019));
      for (var r = 0; r < ((h - 16) / 20).floor(); r++) {
        for (var col = 0; col < 3; col++) {
          if ((i * 7 + r * 3 + col) % 4 == 0) {
            _rect(c, x + 11 + col * 18, top + 12 + r * 20, 8, 10, const Color(0xFFFFD978).withOpacity(0.55));
          }
        }
      }
    }
    // crane with a swinging crate
    final cx = (width * 0.13).roundToDouble();
    const top = 46.0, crane = Color(0xFFC99A2B), dark = Color(0xFF6B4527);
    _segments(c, [
      [cx - 12, horizon, cx - 12, top],
      [cx + 12, horizon, cx + 12, top],
    ], crane, 5);
    for (var y = top; y < horizon - 24; y += 24) {
      _segments(c, [
        [cx - 12, y, cx + 12, y + 24],
        [cx + 12, y, cx - 12, y + 24],
      ], crane, 2);
    }
    _segments(c, [
      [cx - 60, top, cx + 170, top],
    ], _hat, 6);
    _poly(c, [Offset(cx - 56, top), Offset(cx, top - 30), Offset(cx + 166, top)], crane, 2);
    _segments(c, [
      [cx, top - 30, cx, top],
    ], crane, 2);
    _rect(c, cx - 66, top - 2, 26, 20, const Color(0xFF59656B));
    c.save();
    c.translate(cx + 140, top);
    c.rotate(math.sin(t * 0.9) * 7 * math.pi / 180);
    _segments(c, const [
      [0, 0, 0, 70],
    ], const Color(0xFFAAB4BC), 1.6);
    _rect(c, -20, 70, 40, 30, _wood, 3);
    _rectStroke(c, -20, 70, 40, 30, 3, dark, 2);
    _segments(c, const [
      [-20, 70, 20, 100],
      [20, 70, -20, 100],
    ], dark, 2);
    c.restore();
  }

  void _ground(Canvas c, double width, double y, double depth) {
    _rect(c, -2000, y, width + 4000, depth, const Color(0xFF4A3322));
    _rect(c, -2000, y, width + 4000, 9, const Color(0xFF6B4A2F));
    for (var i = 0; i < (width / 26).round(); i++) {
      _circle(c, (i * 97) % width, y + 18 + (i * 29) % math.max(10.0, depth - 26), 2.0 + (i % 3), const Color(0xFF35241A));
    }
  }

  void _cone(Canvas c, double x, double y) {
    c.save();
    c.translate(x, y);
    c.drawPath(_closed([-14, 0, -4, -38, 4, -38, 14, 0]), _fill(const Color(0xFFF2682A)));
    c.drawPath(_closed([-9.5, -16, 9.5, -16, 7, -26, -7, -26]), _fill(Colors.white));
    _rect(c, -18, -2, 36, 6, const Color(0xFFC94F1C), 2);
    c.restore();
  }

  void _earth(Canvas c, bool narrow, double width) {
    if (narrow) {
      _ground(c, width, 320, 40);
      _ground(c, width, 520, 60);
      _rect(c, -2000, 360, 4600, 160, const Color(0xFF2F2116));
      _cone(c, 280, 322);
      _cone(c, 300, 522);
    } else {
      _ground(c, width, 300, 60);
      _cone(c, 296, 304);
      _cone(c, 610, 304);
      _cone(c, 915, 304);
    }
  }
}
