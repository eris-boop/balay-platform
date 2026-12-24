import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/macro_animations.dart';
import '../widgets/motion_art.dart';

/// Gorgeous animated Pomodoro / Deep-Focus Timer with breathing aura rings & XP rewards!
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> with TickerProviderStateMixin {
  int _selectedMinutes = 25;
  int _secondsLeft = 25 * 60;
  bool _running = false;
  String _label = 'Belajar & Produktif';
  Timer? _ticker;
  late final AnimationController _pulseCtrl;

  static const _presets = [15, 25, 45, 60];
  static const _labels = ['Belajar & Produktif', 'Belajar Bahasa', 'Baca Buku', 'Kerja Fokus'];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _pickMinutes(int m) {
    _ticker?.cancel();
    setState(() {
      _running = false;
      _selectedMinutes = m;
      _secondsLeft = m * 60;
    });
  }

  void _toggle() {
    if (_running) {
      _ticker?.cancel();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        t.cancel();
        final store = AppStoreScope.of(context);
        store.logFocusSession(minutes: _selectedMinutes, label: _label);
        setState(() {
          _running = false;
          _secondsLeft = _selectedMinutes * 60;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Mantap! Sesi fokus $_selectedMinutes menit selesai (+${_selectedMinutes.clamp(10, 60)} XP)!'),
          ),
        );
      } else {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  void _finishEarly() {
    final elapsedMin = ((_selectedMinutes * 60 - _secondsLeft) / 60).ceil().clamp(1, _selectedMinutes);
    _ticker?.cancel();
    final store = AppStoreScope.of(context);
    store.logFocusSession(minutes: elapsedMin, label: _label);
    setState(() {
      _running = false;
      _secondsLeft = _selectedMinutes * 60;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Sesi $elapsedMin menit tersimpan (+${elapsedMin.clamp(10, 60)} XP)!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final total = _selectedMinutes * 60;
    final progress = (total - _secondsLeft) / total;
    final mm = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final ss = (_secondsLeft % 60).toString().padLeft(2, '0');

    return Scaffold(
      backgroundColor: Editorial.ink,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('MODE FOKUS', style: AppText.display(size: 17, color: Colors.white)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bolt_rounded, size: 14, color: Editorial.amber),
                    const SizedBox(width: 3),
                    AnimatedCountText(
                      value: store.focusMinutesToday,
                      suffix: ' mnt',
                      style: AppText.label(size: 11.5, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),
            // Activity labels
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: _labels.map((lb) {
                  final active = _label == lb;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SpringTap(
                      onTap: () => setState(() => _label = lb),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: active ? Editorial.amber : Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          lb,
                          style: AppText.label(
                            size: 12,
                            weight: FontWeight.w800,
                            color: active ? Editorial.ink : Colors.white70,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const Spacer(),
            // Breathing radial countdown dial
            SizedBox(
              width: 280,
              height: 280,
              child: AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (_, _) {
                  final pulse = _running ? _pulseCtrl.value : 0.2;
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // Outer breathing aura
                      Container(
                        width: 230 + pulse * 44,
                        height: 230 + pulse * 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.purple.withValues(alpha: 0.12 + pulse * 0.10),
                        ),
                      ),
                      Container(
                        width: 210 + pulse * 20,
                        height: 210 + pulse * 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Editorial.orchid.withValues(alpha: 0.28 + pulse * 0.2),
                            width: 1.5,
                          ),
                        ),
                      ),
                      CustomPaint(
                        size: const Size(216, 216),
                        painter: _FocusRingPainter(progress: progress),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _running ? 'TETAP FOKUS' : 'SIAP MULAI',
                            style: AppText.label(
                              size: 11,
                              weight: FontWeight.w800,
                              color: Editorial.amber,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$mm:$ss',
                            style: AppText.stat(size: 46, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _label,
                            style: AppText.body(size: 12, color: Colors.white60),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
            const Spacer(),
            // Preset durations
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: _presets.map((m) {
                final active = _selectedMinutes == m;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: SpringTap(
                    onTap: () => _pickMinutes(m),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? Colors.white : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        '${m}m',
                        style: AppText.body(
                          size: 14,
                          weight: FontWeight.w800,
                          color: active ? Editorial.ink : Colors.white70,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            // Primary controls
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
              child: Row(
                children: [
                  SpringTap(
                    onTap: () => _pickMinutes(_selectedMinutes),
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.refresh_rounded, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: SpringTap(
                      onTap: _toggle,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        height: 60,
                        decoration: BoxDecoration(
                          color: _running ? Editorial.orchid : Editorial.amber,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              color: Editorial.ink,
                              size: 26,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _running ? 'Jeda' : 'Mulai Fokus',
                              style: AppText.h2(size: 16, color: Editorial.ink),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  SpringTap(
                    onTap: _finishEarly,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Editorial.mint.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_rounded, color: Editorial.mint),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  final double progress;
  _FocusRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = rect.deflate(10);
    canvas.drawArc(
      stroke,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );
    final sweep = (progress.clamp(0.01, 1.0)) * math.pi * 2;
    canvas.drawArc(
      stroke,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = Editorial.amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    final angle = -math.pi / 2 + sweep;
    final r = stroke.width / 2;
    final center = stroke.center;
    final dot = Offset(center.dx + math.cos(angle) * r, center.dy + math.sin(angle) * r);
    canvas.drawCircle(dot, 7, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _FocusRingPainter old) => old.progress != progress;
}
