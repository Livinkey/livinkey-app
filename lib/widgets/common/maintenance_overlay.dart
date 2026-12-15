// lib/widgets/common/maintenance_overlay.dart
//
// Wraps the whole app (see MaterialApp.builder in main.dart).
//  * a "block" maintenance  -> full-screen maintenance screen with a countdown; nothing underneath can be used
//  * an announced / banner-only maintenance -> a banner with a countdown above the app
import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../../services/maintenance_service.dart';

const Color _kInk = Color(0xFF0E1410);
const Color _kGreen = Color(0xFF92C24A);

class MaintenanceOverlay extends StatefulWidget {
  final Widget child;
  const MaintenanceOverlay({super.key, required this.child});

  @override
  State<MaintenanceOverlay> createState() => _MaintenanceOverlayState();
}

class _MaintenanceOverlayState extends State<MaintenanceOverlay> {
  final MaintenanceService _svc = MaintenanceService();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final s = _svc.state.value;
      final now = _svc.now;
      // A boundary was crossed (maintenance started or ended): ask the server what is true now.
      final a = s.active, u = s.upcoming;
      if ((a?.endsAt != null && !now.isBefore(a!.endsAt!)) ||
          (u?.startsAt != null && !now.isBefore(u!.startsAt!))) {
        _svc.poll();
      }
      if (a != null || u != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _fmt(Duration d) {
    var s = d.inSeconds;
    if (s < 0) s = 0;
    final days = s ~/ 86400;
    final h = (s % 86400) ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final x = s % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${days > 0 ? '${days}d ' : ''}${two(h)}:${two(m)}:${two(x)}';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MaintenanceState>(
      valueListenable: _svc.state,
      builder: (context, st, _) {
        final now = _svc.now;
        final active = st.active;
        final blocking = active != null && active.blocking &&
            (active.endsAt == null || now.isBefore(active.endsAt!));

        if (blocking) {
          return Stack(
            children: [
              ExcludeSemantics(child: IgnorePointer(child: widget.child)),
              Positioned.fill(child: _blockScreen(active!, now)),
            ],
          );
        }

        // Banner: announced (counting down to the start) or a banner-only maintenance in progress
        String? bannerText;
        Color bannerColor = const Color(0xFFB45309);
        if (active != null && !active.blocking) {
          bannerColor = const Color(0xFF1D4ED8);
          final left = active.endsAt != null ? ' · ${_fmt(active.endsAt!.difference(now))}' : '';
          bannerText = '${active.title}${active.message.isNotEmpty ? ' – ${active.message}' : ''}$left';
        } else if (st.upcoming != null && st.upcoming!.startsAt != null) {
          final u = st.upcoming!;
          bannerText = 'Maintenance: ${u.title} – starts in ${_fmt(u.startsAt!.difference(now))}'
              '${u.blocking ? '. The app will be unavailable.' : ''}';
        }

        if (bannerText == null) return widget.child;

        return Column(
          children: [
            Material(
              color: bannerColor,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.construction, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          bannerText,
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(context: context, removeTop: true, child: widget.child),
            ),
          ],
        );
      },
    );
  }

  Widget _blockScreen(MaintenanceInfo a, DateTime now) {
    final left = a.endsAt != null ? a.endsAt!.difference(now) : null;
    return Material(
      color: _kInk,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0E1410), Color(0xFF1C2A1F)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.construction_rounded, color: _kGreen, size: 64),
                  const SizedBox(height: 18),
                  Text(
                    a.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    a.message.isNotEmpty ? a.message : 'We are making Livinkey better. Please check back soon.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.45),
                  ),
                  const SizedBox(height: 26),
                  if (left != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        _fmt(left),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('until we are back', style: TextStyle(color: Colors.white54, fontSize: 12)),
                  ] else
                    const Text('We will be back shortly.', style: TextStyle(color: Colors.white54, fontSize: 13)),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    onPressed: _svc.poll,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kGreen,
                      foregroundColor: _kInk,
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Check again', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
