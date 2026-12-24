import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'mascot_painter.dart';

/// Silky slide + fade + subtle scale route transition.
Route<T> balayRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0.05, 0.03), end: Offset.zero).animate(curved),
          child: ScaleTransition(scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved), child: child),
        ),
      );
    },
  );
}

/// Tactile squishy spring press feedback.
class SpringTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;

  const SpringTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.95,
  });

  @override
  State<SpringTap> createState() => _SpringTapState();
}

class _SpringTapState extends State<SpringTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _down ? 90 : 240),
        curve: _down ? Curves.easeOut : Curves.elasticOut,
        child: widget.child,
      ),
    );
  }
}

/// Staggered fade + slide + scale entrance (cancels timer cleanly on dispose).
class StaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration baseDelay;
  final Offset offset;

  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.baseDelay = const Duration(milliseconds: 50),
    this.offset = const Offset(0, 16),
  });

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  late final Animation<Offset> _slide;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
    final curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.94, end: 1.0).animate(curved);
    _slide = Tween<Offset>(begin: widget.offset, end: Offset.zero).animate(curved);

    final delayMs = (widget.index * widget.baseDelay.inMilliseconds).clamp(0, 360);
    if (delayMs == 0) {
      _ctrl.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) => Opacity(
        opacity: _opacity.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: _slide.value,
          child: Transform.scale(scale: _scale.value, child: child),
        ),
      ),
      child: widget.child,
    );
  }
}

/// Fluffy smiling cloud mascot directly inspired by the collage's "Share the vibe" & "Congratulations!" cards!
class FluffyCloudMascot extends StatefulWidget {
  final Color color;
  final Color faceColor;
  final double size;
  final bool happyClosed;
  final bool waving;
  final double speedMultiplier;

  const FluffyCloudMascot({
    super.key,
    required this.color,
    this.faceColor = AppColors.ink,
    this.size = 110,
    this.happyClosed = true,
    this.waving = true,
    this.speedMultiplier = 1.0,
  });

  @override
  State<FluffyCloudMascot> createState() => _FluffyCloudMascotState();
}

class _FluffyCloudMascotState extends State<FluffyCloudMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (2400 / widget.speedMultiplier).round()),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) => CustomPaint(
          painter: _FluffyCloudPainter(
            color: widget.color,
            faceColor: widget.faceColor,
            phase: _ctrl.value,
            happyClosed: widget.happyClosed,
            waving: widget.waving,
          ),
        ),
      ),
    );
  }
}

class _FluffyCloudPainter extends CustomPainter {
  final Color color;
  final Color faceColor;
  final double phase;
  final bool happyClosed;
  final bool waving;

  _FluffyCloudPainter({
    required this.color,
    required this.faceColor,
    required this.phase,
    required this.happyClosed,
    required this.waving,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = phase * math.pi * 2;
    final bob = math.sin(t) * h * 0.04;
    final tilt = math.sin(t * 0.5) * 0.04;

    canvas.save();
    canvas.translate(w * 0.5, h * 0.52 + bob);
    canvas.rotate(tilt);

    final r = w * 0.28;
    // Waving little cloud lines on side
    if (waving) {
      final lineP = Paint()
        ..color = faceColor
        ..strokeWidth = (w * 0.025).clamp(1.8, 3.6)
        ..strokeCap = StrokeCap.round;
      final wave = math.sin(t * 2) * r * 0.14;
      canvas.drawLine(Offset(r * 1.15, -r * 0.15), Offset(r * 1.55, -r * 0.35 + wave), lineP);
      canvas.drawLine(Offset(r * 1.22, r * 0.08), Offset(r * 1.62, r * 0.08 + wave * 0.6), lineP);
      canvas.drawLine(Offset(-r * 1.15, -r * 0.12), Offset(-r * 1.48, -r * 0.32 - wave), lineP);
    }

    // Fluffy scalloped 8-lobe cloud silhouette
    final path = Path();
    const lobes = 8;
    const steps = 140;
    for (int i = 0; i <= steps; i++) {
      final ang = (i / steps) * math.pi * 2;
      final rad = r * (0.98 + 0.16 * math.cos(ang * lobes).abs());
      final x = math.cos(ang) * rad * 1.12;
      final y = math.sin(ang) * rad * 0.94;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    // Soft shadow under cloud
    canvas.drawPath(
      path.shift(Offset(0, h * 0.05)),
      Paint()..color = color.withValues(alpha: 0.16),
    );
    canvas.drawPath(path, Paint()..color = color);

    // Expressive cute face
    final stroke = Paint()
      ..color = faceColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.032).clamp(2.0, 4.0)
      ..strokeCap = StrokeCap.round;

    final ey = -r * 0.06;
    final ex = r * 0.30;

    if (happyClosed) {
      final le = Path()
        ..moveTo(-ex - r * 0.14, ey)
        ..quadraticBezierTo(-ex, ey - r * 0.18, -ex + r * 0.14, ey);
      final re = Path()
        ..moveTo(ex - r * 0.14, ey)
        ..quadraticBezierTo(ex, ey - r * 0.18, ex + r * 0.14, ey);
      canvas.drawPath(le, stroke);
      canvas.drawPath(re, stroke);
    } else {
      canvas.drawCircle(Offset(-ex, ey), r * 0.10, Paint()..color = faceColor);
      canvas.drawCircle(Offset(ex, ey), r * 0.10, Paint()..color = faceColor);
    }

    // Rosy cheeks
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-ex * 1.4, ey + r * 0.22), width: r * 0.22, height: r * 0.12),
      Paint()..color = AppColors.pinkHot.withValues(alpha: 0.35),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(ex * 1.4, ey + r * 0.22), width: r * 0.22, height: r * 0.12),
      Paint()..color = AppColors.pinkHot.withValues(alpha: 0.35),
    );

    final smile = Path()
      ..moveTo(-r * 0.18, ey + r * 0.22)
      ..quadraticBezierTo(0, ey + r * 0.42, r * 0.18, ey + r * 0.22);
    canvas.drawPath(smile, stroke);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FluffyCloudPainter old) =>
      old.phase != phase || old.color != color;
}

/// Cute colored mini mood face inspired by the collage's weekly check-in strip!
class MoodFace extends StatelessWidget {
  final int level; // 0 = tired/angry, 1 = stressed, 2 = meh, 3 = calm, 4 = happy
  final bool selected;
  final double size;

  const MoodFace({
    super.key,
    required this.level,
    this.selected = false,
    this.size = 34,
  });

  @override
  Widget build(BuildContext context) {
    final bg = switch (level) {
      0 => const Color(0xFFFF7A59),
      1 => const Color(0xFFFFB27D),
      2 => const Color(0xFFFFE07A),
      3 => const Color(0xFFE7ECF2),
      _ => const Color(0xFFD6F5E3),
    };
    return AnimatedScale(
      scale: selected ? 1.15 : 1.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.elasticOut,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: selected ? Border.all(color: AppColors.ink, width: 2) : null,
        ),
        child: CustomPaint(painter: _MoodPainter(level: level)),
      ),
    );
  }
}

class _MoodPainter extends CustomPainter {
  final int level;

  _MoodPainter({required this.level});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p = Paint()
      ..color = AppColors.ink.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(Offset(w * 0.35, h * 0.42), w * 0.055, Paint()..color = p.color);
    canvas.drawCircle(Offset(w * 0.65, h * 0.42), w * 0.055, Paint()..color = p.color);

    final m = Path();
    if (level <= 1) {
      m.moveTo(w * 0.33, h * 0.70);
      m.quadraticBezierTo(w * 0.5, h * 0.56, w * 0.67, h * 0.70);
    } else if (level == 2) {
      m.moveTo(w * 0.34, h * 0.64);
      m.lineTo(w * 0.66, h * 0.64);
    } else {
      m.moveTo(w * 0.33, h * 0.60);
      m.quadraticBezierTo(w * 0.5, h * 0.78, w * 0.67, h * 0.60);
    }
    canvas.drawPath(m, p);
  }

  @override
  bool shouldRepaint(covariant _MoodPainter old) => old.level != level;
}

/// Smooth animated curved sparkline chart (inspired by "Collection." Dashboard!).
class AnimatedSparkline extends StatefulWidget {
  final List<double> values;
  final Color lineColor;
  final double height;

  const AnimatedSparkline({
    super.key,
    required this.values,
    this.lineColor = AppColors.purple,
    this.height = 84,
  });

  @override
  State<AnimatedSparkline> createState() => _AnimatedSparklineState();
}

class _AnimatedSparklineState extends State<AnimatedSparkline>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 950))
      ..forward();
  }

  @override
  void didUpdateWidget(covariant AnimatedSparkline old) {
    super.didUpdateWidget(old);
    if (old.values != widget.values) _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) => CustomPaint(
          painter: _SparklinePainter(
            values: widget.values,
            color: widget.lineColor,
            progress: Curves.easeOutCubic.transform(_ctrl.value),
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final double progress;

  _SparklinePainter({required this.values, required this.color, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxV = values.reduce(math.max).clamp(1.0, double.infinity);
    final minV = values.reduce(math.min);
    final span = (maxV - minV).clamp(1.0, double.infinity);

    final pts = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = (values[i] - minV) / span;
      final y = size.height - 14 - norm * (size.height - 28);
      pts.add(Offset(x, y));
    }

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      final midX = (pts[i - 1].dx + pts[i].dx) / 2;
      line.cubicTo(midX, pts[i - 1].dy, midX, pts[i].dy, pts[i].dx, pts[i].dy);
    }

    final clipW = size.width * progress;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, clipW, size.height));

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.24), color.withValues(alpha: 0.0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    if (progress > 0.85) {
      final dot = pts[pts.length - 2];
      canvas.drawCircle(dot, 7, Paint()..color = color.withValues(alpha: 0.22));
      canvas.drawCircle(dot, 4, Paint()..color = color);
      canvas.drawCircle(dot, 2, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) => old.progress != progress;
}

/// Smoothly drifting ambient pastel orbs & twinkling stars.
class FloatingAmbientLayer extends StatefulWidget {
  final Color colorA;
  final Color colorB;
  final bool dense;

  const FloatingAmbientLayer({
    super.key,
    this.colorA = const Color(0xFFFFFFFF),
    this.colorB = AppColors.amber,
    this.dense = false,
  });

  @override
  State<FloatingAmbientLayer> createState() => _FloatingAmbientLayerState();
}

class _FloatingAmbientLayerState extends State<FloatingAmbientLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) => CustomPaint(
          painter: _AmbientPainter(
            t: _ctrl.value * math.pi * 2,
            colorA: widget.colorA,
            colorB: widget.colorB,
            dense: widget.dense,
          ),
        ),
      ),
    );
  }
}

class _AmbientPainter extends CustomPainter {
  final double t;
  final Color colorA;
  final Color colorB;
  final bool dense;

  _AmbientPainter({required this.t, required this.colorA, required this.colorB, required this.dense});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final orbs = [
      (Offset(w * 0.14 + math.sin(t) * 10, h * 0.24 + math.cos(t) * 8), w * 0.12, colorA.withValues(alpha: 0.18)),
      (Offset(w * 0.88 + math.cos(t * 0.8) * 10, h * 0.18 + math.sin(t) * 8), w * 0.10, colorB.withValues(alpha: 0.18)),
      (Offset(w * 0.64 + math.sin(t * 1.2) * 8, h * 0.80 + math.cos(t * 0.9) * 8), w * 0.14, colorA.withValues(alpha: 0.12)),
      if (dense)
        (Offset(w * 0.22 + math.cos(t) * 12, h * 0.78 + math.sin(t * 1.1) * 10), w * 0.12, AppColors.pink.withValues(alpha: 0.24)),
    ];
    for (final o in orbs) {
      canvas.drawCircle(o.$1, o.$2, Paint()..color = o.$3);
    }
    _drawStar(canvas, Offset(w * 0.34, h * 0.20 + math.sin(t * 2) * 3), 6.5 + math.sin(t * 2) * 2.0, colorA.withValues(alpha: 0.65));
    _drawStar(canvas, Offset(w * 0.76, h * 0.72 + math.cos(t * 1.6) * 3), 6.0 + math.cos(t * 2) * 2.0, colorB.withValues(alpha: 0.65));
  }

  void _drawStar(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter old) => old.t != t;
}

/// Expanding breathing concentric halo ring.
class PulseHalo extends StatefulWidget {
  final Color color;
  final double size;

  const PulseHalo({super.key, required this.color, this.size = 240});

  @override
  State<PulseHalo> createState() => _PulseHaloState();
}

class _PulseHaloState extends State<PulseHalo> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, _) => CustomPaint(
            painter: _HaloPainter(
              v1: _ctrl.value,
              v2: (_ctrl.value + 0.5) % 1.0,
              color: widget.color,
            ),
          ),
        ),
      ),
    );
  }
}

class _HaloPainter extends CustomPainter {
  final double v1;
  final double v2;
  final Color color;

  _HaloPainter({required this.v1, required this.v2, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;
    for (final v in [v1, v2]) {
      canvas.drawCircle(
        c,
        maxR * (0.45 + v * 0.55),
        Paint()
          ..color = color.withValues(alpha: (1 - v) * 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0 * (1 - v * 0.5),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HaloPainter old) => old.v1 != v1 || old.v2 != v2;
}

/// Bouncing 3-dot wave typing indicator.
class TypingDots extends StatefulWidget {
  final Color color;
  final double size;

  const TypingDots({super.key, this.color = AppColors.purple, this.size = 7});

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final phase = (_ctrl.value - i * 0.18) % 1.0;
          final dy = -math.sin(phase * math.pi).clamp(0.0, 1.0) * 5.0;
          return Transform.translate(
            offset: Offset(0, dy),
            child: Container(
              width: widget.size,
              height: widget.size,
              margin: const EdgeInsets.symmetric(horizontal: 2.2),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.45 + (i * 0.18)),
                shape: BoxShape.circle,
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Gradient glossy pill button with soft glow (inspired by "Send again" collage button!).
class GradientPillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final Gradient gradient;
  final IconData? icon;

  const GradientPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.loading = false,
    this.gradient = AppColors.warmActionGrad,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: loading ? null : onTap,
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFF472B6).withValues(alpha: 0.30),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Center(
          child: loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: Colors.white, size: 19),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: AppText.body(size: 15.5, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Global celebration confetti/sparkle burst overlay.
class SparkleController extends ChangeNotifier {
  int _seq = 0;
  int get seq => _seq;
  void burst() {
    _seq++;
    notifyListeners();
  }
}

class SparkleBurstOverlay extends StatefulWidget {
  final SparkleController controller;
  final Widget child;

  const SparkleBurstOverlay({super.key, required this.controller, required this.child});

  @override
  State<SparkleBurstOverlay> createState() => _SparkleBurstOverlayState();
}

class _SparkleBurstOverlayState extends State<SparkleBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  final math.Random _rng = math.Random(42);
  List<_Particle> _particles = [];
  int _lastSeq = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
    _lastSeq = widget.controller.seq;
    widget.controller.addListener(_onBurst);
  }

  @override
  void didUpdateWidget(covariant SparkleBurstOverlay old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onBurst);
      widget.controller.addListener(_onBurst);
    }
  }

  void _onBurst() {
    if (widget.controller.seq == _lastSeq) return;
    _lastSeq = widget.controller.seq;
    const colors = [AppColors.purple, AppColors.orange, AppColors.mint, AppColors.pinkHot, AppColors.sky, AppColors.amber];
    _particles = List.generate(26, (i) {
      final angle = -math.pi * 0.9 + _rng.nextDouble() * math.pi * 0.8 + (i.isEven ? 0 : 0.15);
      final speed = 150 + _rng.nextDouble() * 240;
      return _Particle(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 60,
        size: 5 + _rng.nextDouble() * 6,
        color: colors[i % colors.length],
        round: i % 3 == 0,
      );
    });
    _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onBurst);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (_, _) => !_ctrl.isAnimating
                  ? const SizedBox.shrink()
                  : CustomPaint(painter: _SparklePainter(t: _ctrl.value, particles: _particles)),
            ),
          ),
        ),
      ],
    );
  }
}

class _Particle {
  final double vx;
  final double vy;
  final double size;
  final Color color;
  final bool round;
  const _Particle({required this.vx, required this.vy, required this.size, required this.color, required this.round});
}

class _SparklePainter extends CustomPainter {
  final double t;
  final List<_Particle> particles;
  _SparklePainter({required this.t, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width * 0.5, size.height * 0.42);
    final opacity = (1.0 - t).clamp(0.0, 1.0);
    for (final p in particles) {
      final x = origin.dx + p.vx * t * 0.85;
      final y = origin.dy + p.vy * t * 0.85 + 240 * t * t;
      final paint = Paint()..color = p.color.withValues(alpha: opacity);
      if (p.round) {
        canvas.drawCircle(Offset(x, y), p.size * 0.55, paint);
      } else {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(t * 7.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size * 1.4, height: p.size * 0.7),
            const Radius.circular(3),
          ),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter old) => old.t != t;
}

/// Stunning animated Balay Splash screen with fluffy clouds & elastic mascot!
class BalaySplashView extends StatefulWidget {
  final VoidCallback onFinished;
  const BalaySplashView({super.key, required this.onFinished});

  @override
  State<BalaySplashView> createState() => _BalaySplashViewState();
}

class _BalaySplashViewState extends State<BalaySplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _doneTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
    _doneTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _doneTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.sunriseGrad),
        child: Stack(
          children: [
            const Positioned.fill(
              child: FloatingAmbientLayer(colorA: AppColors.purple, colorB: AppColors.orange, dense: true),
            ),
            Center(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) {
                  final pop = Curves.elasticOut.transform((_ctrl.value * 1.25).clamp(0.0, 1.0));
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          const PulseHalo(color: AppColors.purple, size: 220),
                          Positioned(
                            left: -24,
                            top: 8,
                            child: Transform.scale(
                              scale: pop,
                              child: const FluffyCloudMascot(
                                color: AppColors.ink,
                                faceColor: Colors.white,
                                size: 96,
                                waving: false,
                              ),
                            ),
                          ),
                          Positioned(
                            right: -24,
                            bottom: 14,
                            child: Transform.scale(
                              scale: pop,
                              child: const FluffyCloudMascot(
                                color: AppColors.amber,
                                faceColor: AppColors.ink,
                                size: 92,
                              ),
                            ),
                          ),
                          Transform.scale(
                            scale: 0.4 + pop * 0.6,
                            child: const AnimatedMascot(
                              coach: CoachId.kiko,
                              pose: MascotPose.wave,
                              size: 132,
                              rimColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('balay', style: AppText.brand(size: 52, color: AppColors.ink, letterSpacing: -1.4)),
                          Text('.', style: AppText.brand(size: 52, color: AppColors.purple)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Bareng teman, hari makin teratur',
                        style: AppText.body(size: 14, color: AppColors.inkMuted, weight: FontWeight.w600),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Share the vibe" fluffy cloud card directly inspired by the center screen of the collage!
class ShareTheVibeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onPressed;

  const ShareTheVibeCard({
    super.key,
    this.title = 'Ajak Temanmu!',
    this.subtitle = 'Seru banget kalau chat, bikin grup & lari bareng teman asli yang sudah daftar Balay.',
    this.buttonLabel = '+ Undang Teman',
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.divider),
        boxShadow: AppShadows.softCard,
      ),
      child: Column(
        children: [
          SizedBox(
            height: 122,
            child: Stack(
              alignment: Alignment.center,
              children: const [
                Positioned.fill(
                  child: FloatingAmbientLayer(colorA: AppColors.sky, colorB: AppColors.pink),
                ),
                Positioned(
                  left: 34,
                  top: 0,
                  child: FluffyCloudMascot(
                    color: AppColors.ink,
                    faceColor: Colors.white,
                    size: 98,
                    waving: false,
                    speedMultiplier: 0.9,
                  ),
                ),
                Positioned(
                  right: 32,
                  bottom: 0,
                  child: FluffyCloudMascot(
                    color: AppColors.amber,
                    faceColor: AppColors.ink,
                    size: 96,
                    speedMultiplier: 1.15,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(title, style: AppText.display(size: 21), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppText.body(size: 13, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 16),
          SpringTap(
            onTap: onPressed,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                buttonLabel,
                style: AppText.body(size: 14.5, weight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Congratulations!" celebration dialog matching bottom-center collage screen!
void showCongratsDialog(BuildContext context, {required String title, required String message}) {
  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: AppColors.canvas,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 120,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.amberSoft,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: const [
                  Positioned(left: 16, child: FluffyCloudMascot(color: AppColors.sky, size: 78, waving: false)),
                  Positioned(right: 16, child: FluffyCloudMascot(color: AppColors.purple, faceColor: Colors.white, size: 78, waving: false)),
                  FluffyCloudMascot(color: AppColors.amber, size: 96),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(title, style: AppText.display(size: 21), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(message, style: AppText.body(size: 13, color: AppColors.inkMuted), textAlign: TextAlign.center),
            const SizedBox(height: 18),
            GradientPillButton(
              label: 'Lanjutkan!',
              gradient: const LinearGradient(colors: [Color(0xFFFFB800), Color(0xFFFF9636)]),
              onTap: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}
