import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Handcrafted color tokens matching the two new editorial references
/// (Periwinkle / Lavender / Tangerine / Honey / Orchid / Crisp Pitch Black).
class Editorial {
  Editorial._();

  static const Color ink = Color(0xFF111218);
  static const Color periwinkle = Color(0xFF97B2FF);
  static const Color periwinkleSoft = Color(0xFFECF1FF);
  static const Color lavender = Color(0xFFCBB6FF);
  static const Color lavenderSoft = Color(0xFFF3EEFF);
  static const Color orange = Color(0xFFFF9234);
  static const Color amber = Color(0xFFFFBE4F);
  static const Color orchid = Color(0xFFEC93FF);
  static const Color pink = Color(0xFFFF62B0);
  static const Color mint = Color(0xFF63DCAB);
}

/// 3D-shaded glossy spinning 6-petal flower (straight from "Daily Challenge" reference!).
class SpinningFlower3D extends StatefulWidget {
  final double size;
  final Color colorA;
  final Color colorB;

  const SpinningFlower3D({
    super.key,
    this.size = 96,
    this.colorA = const Color(0xFFFFD86F),
    this.colorB = const Color(0xFFFF9A2E),
  });

  @override
  State<SpinningFlower3D> createState() => _SpinningFlower3DState();
}

class _SpinningFlower3DState extends State<SpinningFlower3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 12))
      ..repeat();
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
        builder: (_, _) {
          final pulse = 1.0 + math.sin(_ctrl.value * math.pi * 6) * 0.04;
          return Transform.scale(
            scale: pulse,
            child: CustomPaint(
              painter: _FlowerPainter(
                angle: _ctrl.value * math.pi * 2,
                colorA: widget.colorA,
                colorB: widget.colorB,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FlowerPainter extends CustomPainter {
  final double angle;
  final Color colorA;
  final Color colorB;

  _FlowerPainter({required this.angle, required this.colorA, required this.colorB});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;
    canvas.save();
    canvas.translate(c.dx, c.dy);

    // Soft grounded shadow layer
    canvas.save();
    canvas.translate(0, size.height * 0.06);
    canvas.rotate(angle);
    final shadowPaint = Paint()..color = colorB.withValues(alpha: 0.34);
    for (int i = 0; i < 6; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, -r * 0.48), width: r * 0.46, height: r * 0.94),
          Radius.circular(r * 0.23),
        ),
        shadowPaint,
      );
      canvas.restore();
    }
    canvas.restore();

    // Extruded glossy body
    canvas.rotate(angle);
    final rect = Rect.fromCircle(center: Offset.zero, radius: r);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [colorA, colorB],
      ).createShader(rect);

    for (int i = 0; i < 6; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, -r * 0.48), width: r * 0.44, height: r * 0.92),
          Radius.circular(r * 0.22),
        ),
        paint,
      );
      // Specular inner sheen
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(-r * 0.06, -r * 0.56), width: r * 0.14, height: r * 0.44),
          Radius.circular(r * 0.1),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.28),
      );
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, r * 0.24, Paint()..color = colorB);
    canvas.drawCircle(Offset(-r * 0.05, -r * 0.05), r * 0.14, Paint()..color = Colors.white.withValues(alpha: 0.32));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FlowerPainter old) => old.angle != angle;
}

/// Mesmerizing layered translucent ribbon ring (straight from Image 1 "AI Assistant"!).
class AiRibbonOrb extends StatefulWidget {
  final double size;
  final bool active;

  const AiRibbonOrb({super.key, this.size = 136, this.active = true});

  @override
  State<AiRibbonOrb> createState() => _AiRibbonOrbState();
}

class _AiRibbonOrbState extends State<AiRibbonOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 6))
      ..repeat();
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
          painter: _RibbonOrbPainter(
            t: _ctrl.value * math.pi * 2,
            boost: widget.active ? 1.0 : 0.45,
          ),
        ),
      ),
    );
  }
}

class _RibbonOrbPainter extends CustomPainter {
  final double t;
  final double boost;

  _RibbonOrbPainter({required this.t, required this.boost});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final baseR = size.width * 0.36;

    // Soft ambient halo glow
    canvas.drawCircle(
      c,
      baseR * 1.15,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withValues(alpha: 0.42), Colors.white.withValues(alpha: 0.0)],
        ).createShader(Rect.fromCircle(center: c, radius: baseR * 1.15)),
    );

    // 7 swirling harmonic white ribbons
    for (int layer = 0; layer < 7; layer++) {
      final path = Path();
      final phase = t + layer * 0.48;
      final amp = baseR * (0.10 + (layer % 3) * 0.05) * boost;
      const steps = 100;
      for (int i = 0; i <= steps; i++) {
        final a = (i / steps) * math.pi * 2;
        final wobble = math.sin(a * 4 + phase) * amp + math.cos(a * 3 - phase * 0.7) * amp * 0.55;
        final rad = baseR + wobble;
        final x = c.dx + math.cos(a) * rad;
        final y = c.dy + math.sin(a) * rad;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: layer == 0 ? 0.85 : 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = layer == 0 ? 2.6 : (3.6 - layer * 0.28).clamp(1.2, 4.0),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RibbonOrbPainter old) => old.t != t || old.boost != boost;
}

/// Gently swinging glossy 3D bell sticker (straight from Image 2 "Yoga Group"!).
class SwingBell3D extends StatefulWidget {
  final double size;
  final int badge;

  const SwingBell3D({super.key, this.size = 56, this.badge = 1});

  @override
  State<SwingBell3D> createState() => _SwingBell3DState();
}

class _SwingBell3DState extends State<SwingBell3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))
      ..repeat();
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
        builder: (_, _) {
          final swing = math.sin(_ctrl.value * math.pi * 2) * 0.14;
          return Transform.rotate(
            alignment: Alignment.topCenter,
            angle: swing,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                CustomPaint(size: Size(widget.size, widget.size), painter: _BellPainter()),
                if (widget.badge > 0)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: const Color(0xFF9C7CFF),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.8),
                      ),
                      child: Center(
                        child: Text(
                          '${widget.badge}',
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BellPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = Path()
      ..moveTo(w * 0.5, h * 0.14)
      ..cubicTo(w * 0.24, h * 0.16, w * 0.22, h * 0.48, w * 0.12, h * 0.72)
      ..lineTo(w * 0.88, h * 0.72)
      ..cubicTo(w * 0.78, h * 0.48, w * 0.76, h * 0.16, w * 0.5, h * 0.14)
      ..close();

    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFCBB6FF), Color(0xFF8167F0)],
        ).createShader(Offset.zero & size),
    );
    // Clapper
    canvas.drawCircle(Offset(w * 0.5, h * 0.78), w * 0.10, Paint()..color = const Color(0xFF6B53D6));
    // Specular highlight
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.36, h * 0.38), width: w * 0.13, height: h * 0.26),
      Paint()..color = Colors.white.withValues(alpha: 0.36),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Crisp circular lesson/progress ring ("2/3", "1/3" straight from Image 1 center!).
class CircularCountRing extends StatelessWidget {
  final int done;
  final int total;
  final double size;
  final Color trackColor;
  final Color fillColor;
  final Color textColor;

  const CircularCountRing({
    super.key,
    required this.done,
    required this.total,
    this.size = 46,
    this.trackColor = const Color(0x33111218),
    this.fillColor = Editorial.ink,
    this.textColor = Editorial.ink,
  });

  @override
  Widget build(BuildContext context) {
    final pct = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: pct),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => CustomPaint(
              size: Size(size, size),
              painter: _RingPainter(progress: v, track: trackColor, fill: fillColor),
            ),
          ),
          Text(
            '$done/$total',
            style: AppText.label(size: size * 0.24, weight: FontWeight.w800, color: textColor),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color track;
  final Color fill;

  _RingPainter({required this.progress, required this.track, required this.fill});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(3, 3, size.width - 6, size.height - 6);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..color = fill
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress;
}

/// Real 3D perspective card flip for Duolingo-style vocabulary flashcards!
class FlipCard3D extends StatelessWidget {
  final bool showBack;
  final Widget front;
  final Widget back;

  const FlipCard3D({
    super.key,
    required this.showBack,
    required this.front,
    required this.back,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: showBack ? 0 : math.pi, end: showBack ? math.pi : 0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (_, angle, _) {
        final isBack = angle > math.pi / 2;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(angle),
          child: isBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(math.pi),
                  child: back,
                )
              : front,
        );
      },
    );
  }
}

/// Floating black/white doodle stickers moving gently (from Image 1 left hero!).
class FloatingDoodles extends StatefulWidget {
  const FloatingDoodles({super.key});

  @override
  State<FloatingDoodles> createState() => _FloatingDoodlesState();
}

class _FloatingDoodlesState extends State<FloatingDoodles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 5))
      ..repeat();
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
        builder: (_, _) => CustomPaint(painter: _DoodlePainter(t: _ctrl.value * math.pi * 2)),
      ),
    );
  }
}

class _DoodlePainter extends CustomPainter {
  final double t;
  _DoodlePainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Editorial.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final h = size.height;
    final d1 = math.sin(t) * 5;
    final d2 = math.cos(t * 1.2) * 5;

    // Tiny sparkles & geometric cube/calendar/bulb cues
    canvas.drawCircle(Offset(w * 0.12, h * 0.25 + d1), 7, p);
    canvas.drawCircle(Offset(w * 0.12, h * 0.25 + d1), 2.5, Paint()..color = Editorial.ink);

    canvas.save();
    canvas.translate(w * 0.86, h * 0.28 + d2);
    canvas.rotate(math.sin(t) * 0.25);
    canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 15, height: 15), p);
    canvas.restore();

    // Plus marks
    for (final pt in [Offset(w * 0.24, h * 0.72 + d2), Offset(w * 0.76, h * 0.74 - d1)]) {
      canvas.drawLine(pt + const Offset(-5, 0), pt + const Offset(5, 0), p);
      canvas.drawLine(pt + const Offset(0, -5), pt + const Offset(0, 5), p);
    }

    // Starburst dot
    final sb = Offset(w * 0.82, h * 0.56 + d1);
    for (int i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + t * 0.4;
      canvas.drawLine(
        sb + Offset(math.cos(a) * 3, math.sin(a) * 3),
        sb + Offset(math.cos(a) * 8, math.sin(a) * 8),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DoodlePainter old) => old.t != t;
}
