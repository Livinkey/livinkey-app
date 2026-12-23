// lib/widgets/common/maintenance_scene.dart
//
// Full-screen animated maintenance screen: the same layout, text and behaviour as the admin panel's.
// The drawing and its motion live in maintenance_art.dart.
import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:google_fonts/google_fonts.dart';
import 'maintenance_art.dart';

const Color _kGreen = Color(0xFF92C24A);
const Color _kSoft = Color(0xFFB9DC85);

class MaintenanceSceneScreen extends StatefulWidget {
  final String title;
  final String message;
  final DateTime? startsAt;
  final DateTime? endsAt;

  /// Server time, so a wrong phone clock cannot break the countdown.
  final DateTime Function() now;
  final Future<void> Function() onRetry;

  const MaintenanceSceneScreen({
    super.key,
    required this.title,
    required this.message,
    required this.startsAt,
    required this.endsAt,
    required this.now,
    required this.onRetry,
  });

  @override
  State<MaintenanceSceneScreen> createState() => _MaintenanceSceneScreenState();
}

class _MaintenanceSceneScreenState extends State<MaintenanceSceneScreen> with TickerProviderStateMixin {
  final MaintenanceSceneModel _model = MaintenanceSceneModel();
  late final Ticker _ticker;
  late final AnimationController _pulse;
  Duration _last = Duration.zero;
  String _status = 'Tip: tap a worker to say hello.';
  bool _checking = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    _ticker = createTicker((elapsed) {
      final dt = math.min(0.05, (elapsed - _last).inMicroseconds / 1e6);
      _last = elapsed;
      _model.advance(dt);
    });
    // The screen under us must not keep the keyboard open.
    WidgetsBinding.instance.addPostFrameCallback((_) => FocusManager.instance.primaryFocus?.unfocus());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _model.advance(0.0001);
    // "Reduce motion" on the device: start paused, the person can still press Play.
    _setPaused(MediaQuery.of(context).disableAnimations);
  }

  void _setPaused(bool paused) {
    _model.paused = paused;
    if (paused) {
      _ticker.stop();
      _pulse.stop();
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _pulse.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _retry() async {
    setState(() => _checking = true);
    await widget.onRetry();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _status = 'Still under maintenance. We will reopen automatically.';
    });
  }

  void _cheer() {
    setState(() {
      _status = _model.cheer();
      if (_model.paused) _setPaused(false);
    });
  }

  TextStyle _font(double size, {Color color = Colors.white, FontWeight weight = FontWeight.w400, double? height, double? spacing}) =>
      GoogleFonts.inter(fontSize: size, color: color, fontWeight: weight, height: height, letterSpacing: spacing);

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final narrow = size.width < 720;
    final compact = !narrow && size.height <= 860;

    return MediaQuery(
      data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.2)),
      child: Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: Material(
          color: const Color(0xFF08111A),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF08111A), Color(0xFF10241F), Color(0xFF1F3A26)],
                stops: [0, 0.55, 1],
              ),
            ),
            child: CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    children: [
                      _head(size, mq.padding, compact),
                      if (narrow) ...[
                        const Spacer(),
                        AspectRatio(aspectRatio: 600 / 560, child: _stage()),
                      ] else
                        Expanded(child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 240), child: _stage())),
                      _groundStrip(mq.padding),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stage() => Builder(
        builder: (context) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final box = context.findRenderObject() as RenderBox;
            final said = _model.tap(d.localPosition, box.size);
            if (said != null) setState(() => _status = said);
          },
          child: Semantics(
            label: 'Animation of a maintenance crew digging, sawing and repairing',
            // Screen readers cannot tap a drawing, so offer the same hellos as actions.
            customSemanticsActions: {
              for (var i = 0; i < _model.crewNames.length; i++)
                CustomSemanticsAction(label: 'Say hello to the ${_model.crewNames[i].toLowerCase()}'): () =>
                    setState(() => _status = _model.hello(i)),
            },
            child: RepaintBoundary(
              child: CustomPaint(painter: MaintenancePainter(_model), child: const SizedBox.expand()),
            ),
          ),
        ),
      );

  Widget _groundStrip(EdgeInsets safe) => Container(
        width: double.infinity,
        color: const Color(0xFF2B1D12),
        padding: EdgeInsets.fromLTRB(16, 0, 16, 14 + safe.bottom),
        child: Text(
          'Thank you for your patience. This screen reopens by itself when the work is done.',
          textAlign: TextAlign.center,
          style: _font(12, color: const Color(0xFFBFA98F)),
        ),
      );

  Widget _head(Size size, EdgeInsets safe, bool compact) {
    final w = size.width, h = size.height;
    double vw(double p, double lo, double hi) => (w * p / 100).clamp(lo, hi);
    double vh(double p, double lo, double hi) => (h * p / 100).clamp(lo, hi);
    final end = widget.endsAt;
    final start = widget.startsAt;
    final now = widget.now();
    final left = end == null ? 0 : math.max(0, end.difference(now).inSeconds);
    final timed = end != null && start != null && end.isAfter(start);
    final pct = timed
        ? (now.difference(start).inMilliseconds / end.difference(start).inMilliseconds * 100).clamp(0.0, 100.0).round()
        : 0;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, safe.top + (compact ? 13 : vh(3, 16, 35)), 18, 8),
        child: Column(
          children: [
            Image.asset(
              'assets/images/general_logo.png',
              height: compact ? 26 : 34,
              semanticLabel: 'Livinkey',
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
            SizedBox(height: compact ? 6 : vh(1.6, 8, 16)),
            _pill(),
            SizedBox(height: compact ? 7 : 11),
            Semantics(
              header: true,
              child: Text(
                widget.title,
                textAlign: TextAlign.center,
                style: _font(compact ? 26 : vw(4.2, 23, 37), weight: FontWeight.w800, height: 1.2),
              ),
            ),
            SizedBox(height: compact ? 4 : 7),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: compact ? 760 : 600),
              child: Text(
                widget.message,
                textAlign: TextAlign.center,
                style: _font(compact ? 15 : vw(2.2, 15, 17), color: const Color(0xFFC9D8CC), height: compact ? 1.45 : 1.6),
              ),
            ),
            if (left > 0) ...[
              SizedBox(height: compact ? 9 : vh(2, 11, 19)),
              _countdown(left, vw, compact),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text('We will be back shortly.', style: _font(16, color: _kSoft, weight: FontWeight.w600)),
              ),
            if (timed) ...[
              SizedBox(height: compact ? 9 : 14),
              _progress(pct),
              const SizedBox(height: 6),
              Text('$pct% of the planned maintenance time has passed',
                  textAlign: TextAlign.center, style: _font(12, color: const Color(0xFF8FA596))),
            ],
            SizedBox(height: compact ? 10 : vh(2, 11, 18)),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 9,
              runSpacing: 9,
              children: [
                _button(_checking ? 'Checking…' : 'Check again', _checking ? null : _retry, primary: true, compact: compact),
                _button('Cheer the crew', _cheer, compact: compact),
                _button(_model.paused ? 'Play animation' : 'Pause animation',
                    () => setState(() => _setPaused(!_model.paused)),
                    compact: compact),
              ],
            ),
            SizedBox(height: compact ? 5 : 9),
            Semantics(
              liveRegion: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 20),
                child: Text(_status, textAlign: TextAlign.center, style: _font(13.5, color: _kSoft)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Crew at work" with the pulsing amber dot.
  Widget _pill() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFFFC93C).withOpacity(0.1),
          border: Border.all(color: const Color(0xFFFFC93C).withOpacity(0.35)),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) {
                final t = Curves.easeOut.transform(_pulse.value);
                return Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFC93C),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: const Color(0xFFFFC93C).withOpacity(0.6 * (1 - t)), spreadRadius: 9 * t)],
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
            Text('CREW AT WORK', style: _font(11.5, color: const Color(0xFFFFD978), weight: FontWeight.w700, spacing: 1.4)),
          ],
        ),
      );

  Widget _countdown(int left, double Function(double, double, double) vw, bool compact) {
    final days = left ~/ 86400;
    final parts = <MapEntry<String, int>>[
      if (days > 0) MapEntry('DAYS', days),
      MapEntry('HOURS', left % 86400 ~/ 3600),
      MapEntry('MIN', left % 3600 ~/ 60),
      MapEntry('SEC', left % 60),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: vw(1.5, 6, 13),
      runSpacing: 6,
      children: [
        for (final p in parts)
          Container(
            constraints: BoxConstraints(minWidth: vw(17, 62, 86)),
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: compact ? 5 : 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.07),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: IntrinsicWidth(
              child: Column(
                children: [
                  Text(
                    p.value.toString().padLeft(2, '0'),
                    style: _font(compact ? 23 : vw(5.5, 24, 35), weight: FontWeight.w800, height: 1.15)
                        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  Text(p.key, style: _font(10.5, color: const Color(0xFF9FB4A4), spacing: 1.3)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _progress(int pct) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: 6,
            color: Colors.white.withOpacity(0.1),
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: pct / 100),
              duration: const Duration(seconds: 1),
              builder: (context, value, _) => FractionallySizedBox(
                widthFactor: value,
                heightFactor: 1,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.circular(99)),
                    gradient: LinearGradient(colors: [_kGreen, Color(0xFFD4EE9F)]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _button(String label, VoidCallback? onPressed, {bool primary = false, required bool compact}) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: primary ? _kGreen : Colors.white.withOpacity(0.06),
          foregroundColor: primary ? const Color(0xFF0E1410) : Colors.white,
          disabledForegroundColor: const Color(0xFF0E1410),
          minimumSize: const Size(0, 40),
          padding: EdgeInsets.symmetric(horizontal: compact ? 15 : 17, vertical: compact ? 9 : 11),
          side: BorderSide(color: primary ? _kGreen : Colors.white.withOpacity(0.2)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: Text(label,
            style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600)),
      );
}
