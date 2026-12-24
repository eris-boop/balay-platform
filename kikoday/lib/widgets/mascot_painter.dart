import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';

/// Animated rubber-hose mascot inspired directly by BOTH reference videos:
/// - KIKO: Purple blob mascot waving/peeking (Video 1 "worly")
/// - STELLA: Green bean with athletic headband (Video 2 #01 STELLA)
/// - WENDY: Hot pink flower/cloud blob (Video 2 #02 WENDY)
/// - EMILY: Sunny amber star (Video 2 #03 EMILY)
class AnimatedMascot extends StatefulWidget {
  final CoachId coach;
  final MascotPose pose;
  final double size;
  final bool showLegs;
  final bool showShadow;
  final bool animate;
  final Color? bodyColorOverride;
  final Color? rimColor;

  const AnimatedMascot({
    super.key,
    required this.coach,
    this.pose = MascotPose.wave,
    this.size = 150,
    this.showLegs = true,
    this.showShadow = false,
    this.animate = true,
    this.bodyColorOverride,
    this.rimColor,
  });

  @override
  State<AnimatedMascot> createState() => _AnimatedMascotState();
}

class _AnimatedMascotState extends State<AnimatedMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: widget.pose == MascotPose.run ? 620 : 2200,
      ),
    );
    if (widget.animate) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose) {
      _ctrl.duration = Duration(
        milliseconds: widget.pose == MascotPose.run ? 620 : 2200,
      );
      if (widget.animate) _ctrl.repeat();
    }
    if (oldWidget.animate != widget.animate) {
      if (widget.animate) {
        _ctrl.repeat();
      } else {
        _ctrl.stop();
      }
    }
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
        builder: (context, _) {
          return CustomPaint(
            painter: _MascotPainter(
              coach: widget.coach,
              pose: widget.pose,
              phase: _ctrl.value,
              showLegs: widget.showLegs,
              showShadow: widget.showShadow,
              colorOverride: widget.bodyColorOverride,
              rimColor: widget.rimColor,
            ),
          );
        },
      ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  final CoachId coach;
  final MascotPose pose;
  final double phase;
  final bool showLegs;
  final bool showShadow;
  final Color? colorOverride;
  final Color? rimColor;

  _MascotPainter({
    required this.coach,
    required this.pose,
    required this.phase,
    required this.showLegs,
    required this.showShadow,
    this.colorOverride,
    this.rimColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = phase * math.pi * 2;
    final profile = CoachProfile.byId(coach);
    final bodyColor = colorOverride ?? profile.primary;

    final isRunning = pose == MascotPose.run;
    final isStretch = pose == MascotPose.stretch;
    final bounce = isRunning
        ? math.sin(t * 2).abs() * -h * 0.055
        : math.sin(t) * h * 0.022;
    final tilt = isRunning
        ? math.sin(t) * 0.08
        : isStretch
            ? math.sin(t) * 0.045
            : math.sin(t * 0.5) * 0.025;
    final blinking = (phase > 0.92 && phase < 0.96) && !isStretch;

    final inkStroke = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.026).clamp(2.0, 5.5)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final thinStroke = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.018).clamp(1.6, 3.6)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bodyPaint = Paint()
      ..color = bodyColor
      ..style = PaintingStyle.fill;

    // Optional ground shadow
    if (showShadow) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.915),
          width: w * (isRunning ? 0.34 : 0.42),
          height: h * 0.06,
        ),
        Paint()..color = AppColors.ink.withValues(alpha: 0.10),
      );
    }

    canvas.save();
    canvas.translate(w * 0.5, h * 0.48 + bounce);
    canvas.rotate(tilt);

    final r = w * 0.295;

    // 1. Legs (drawn behind body)
    if (showLegs) {
      final swing = isRunning ? math.sin(t) * r * 0.32 : math.sin(t) * r * 0.04;
      final hipY = r * 0.72;
      final footY = h * 0.40;
      // Left leg
      final lPath = Path()
        ..moveTo(-r * 0.32, hipY)
        ..quadraticBezierTo(-r * 0.38 - swing * 0.6, (hipY + footY) * 0.52,
            -r * 0.36 - swing, footY - (isRunning ? math.max(0, math.cos(t)) * r * 0.2 : 0))
        ..lineTo(-r * 0.52 - swing, footY - (isRunning ? math.max(0, math.cos(t)) * r * 0.2 : 0));
      // Right leg
      final rPath = Path()
        ..moveTo(r * 0.32, hipY)
        ..quadraticBezierTo(r * 0.38 + swing * 0.6, (hipY + footY) * 0.52,
            r * 0.36 + swing, footY - (isRunning ? math.max(0, -math.cos(t)) * r * 0.2 : 0))
        ..lineTo(r * 0.52 + swing, footY - (isRunning ? math.max(0, -math.cos(t)) * r * 0.2 : 0));
      canvas.drawPath(lPath, thinStroke);
      canvas.drawPath(rPath, thinStroke);
    }

    // 2. Arms (rubber-hose style matching Video 1 & 2)
    _drawArms(canvas, r, t, coach == CoachId.kiko ? inkStroke : thinStroke);

    // 3. Body silhouette by coach
    final bodyPath = _buildBodyPath(r);
    canvas.drawPath(bodyPath, bodyPaint);

    // Subtle soft highlight sheen on top-left
    canvas.save();
    canvas.clipPath(bodyPath);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-r * 0.32, -r * 0.42),
        width: r * 0.72,
        height: r * 0.36,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );

    // Stella's signature athletic headband (Video 2 #01 STELLA)
    if (coach == CoachId.stella) {
      final bandRect = Rect.fromLTWH(-r * 1.2, -r * 0.56, r * 2.4, r * 0.22);
      canvas.drawRect(
        bandRect,
        Paint()..color = const Color(0xFF609831),
      );
      canvas.drawLine(
        Offset(-r * 1.2, -r * 0.56),
        Offset(r * 1.2, -r * 0.56),
        Paint()
          ..color = AppColors.ink.withValues(alpha: 0.28)
          ..strokeWidth = (w * 0.012).clamp(1.2, 2.2),
      );
      canvas.drawLine(
        Offset(-r * 1.2, -r * 0.34),
        Offset(r * 1.2, -r * 0.34),
        Paint()
          ..color = AppColors.ink.withValues(alpha: 0.28)
          ..strokeWidth = (w * 0.012).clamp(1.2, 2.2),
      );
    }
    canvas.restore();

    // Optional rim/sticker outline (great for Kiko standing on deep purple hero!)
    if (rimColor != null) {
      canvas.drawPath(
        bodyPath,
        Paint()
          ..color = rimColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = (w * 0.022).clamp(1.8, 3.6),
      );
    } else if (coach != CoachId.kiko) {
      canvas.drawPath(
        bodyPath,
        Paint()
          ..color = AppColors.ink.withValues(alpha: 0.12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (w * 0.012).clamp(1.0, 2.0),
      );
    }

    // 4. Expressive face
    _drawFace(canvas, r, t, blinking, thinStroke);

    // 5. Little prop accents based on pose
    if (pose == MascotPose.eat) {
      _drawFoodSparkle(canvas, r, t);
    } else if (pose == MascotPose.think) {
      _drawSparkle(canvas, Offset(r * 0.92, -r * 0.82), r * 0.24, AppColors.amber);
      _drawSparkle(canvas, Offset(r * 1.16, -r * 0.45), r * 0.15, AppColors.pinkHot);
    } else if (pose == MascotPose.run) {
      // Motion speed lines behind mascot
      final linePaint = Paint()
        ..color = AppColors.ink.withValues(alpha: 0.35)
        ..strokeWidth = (w * 0.016).clamp(1.4, 3.0)
        ..strokeCap = StrokeCap.round;
      final shift = (phase * 12) % 10;
      canvas.drawLine(Offset(-r * 1.55 - shift, -r * 0.15), Offset(-r * 1.18 - shift, -r * 0.15), linePaint);
      canvas.drawLine(Offset(-r * 1.48 - shift, r * 0.18), Offset(-r * 1.16 - shift, r * 0.18), linePaint);
    }

    canvas.restore();
  }

  Path _buildBodyPath(double r) {
    switch (coach) {
      case CoachId.kiko:
        // Video 1 round/oval bouncy purple blob
        return Path()
          ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: r * 1.98, height: r * 2.08),
            Radius.circular(r * 0.96),
          ));
      case CoachId.stella:
        // Video 2 green rounded pill/bean
        return Path()
          ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: r * 1.72, height: r * 2.06),
            Radius.circular(r * 0.84),
          ));
      case CoachId.wendy:
        // Video 2 cute 6-petal flower / cloud blob
        final p = Path();
        const lobes = 6;
        const steps = 120;
        for (int i = 0; i <= steps; i++) {
          final angle = (i / steps) * math.pi * 2;
          final rad = r * (0.91 + 0.19 * math.cos(angle * lobes));
          final x = math.cos(angle) * rad * 1.06;
          final y = math.sin(angle) * rad;
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        p.close();
        return p;
      case CoachId.emily:
        // Video 2 chunky soft rounded 5-point star
        final p = Path();
        const points = 5;
        final outer = r * 1.18;
        final inner = r * 0.64;
        final vertices = <Offset>[];
        for (int i = 0; i < points * 2; i++) {
          final angle = -math.pi / 2 + i * math.pi / points;
          final rad = i.isEven ? outer : inner;
          vertices.add(Offset(math.cos(angle) * rad, math.sin(angle) * rad + r * 0.06));
        }
        for (int i = 0; i < vertices.length; i++) {
          final curr = vertices[i];
          final prev = vertices[(i - 1 + vertices.length) % vertices.length];
          final next = vertices[(i + 1) % vertices.length];
          final p1 = Offset.lerp(curr, prev, 0.28)!;
          final p2 = Offset.lerp(curr, next, 0.28)!;
          if (i == 0) {
            p.moveTo(p1.dx, p1.dy);
          } else {
            p.lineTo(p1.dx, p1.dy);
          }
          p.quadraticBezierTo(curr.dx, curr.dy, p2.dx, p2.dy);
        }
        p.close();
        return p;
    }
  }

  void _drawArms(Canvas canvas, double r, double t, Paint p) {
    final wave = math.sin(t) * r * 0.24;
    final left = Path();
    final right = Path();

    switch (pose) {
      case MascotPose.wave:
        left
          ..moveTo(-r * 0.78, -r * 0.06)
          ..quadraticBezierTo(-r * 1.24, -r * 0.30, -r * 1.22, -r * 0.76 + wave * 0.5);
        right
          ..moveTo(r * 0.78, -r * 0.02)
          ..quadraticBezierTo(r * 1.26, -r * 0.25, r * 1.32, -r * 0.72 - wave);
        _drawHand(canvas, Offset(-r * 1.22, -r * 0.76 + wave * 0.5), r * 0.09, p);
        _drawHand(canvas, Offset(r * 1.32, -r * 0.72 - wave), r * 0.09, p);
        break;
      case MascotPose.peek:
        left
          ..moveTo(-r * 0.76, r * 0.28)
          ..quadraticBezierTo(-r * 1.18, r * 0.56, -r * 0.96, r * 0.88);
        right
          ..moveTo(r * 0.76, r * 0.28)
          ..quadraticBezierTo(r * 1.18, r * 0.56, r * 0.96, r * 0.88);
        break;
      case MascotPose.stretch:
        final s = math.sin(t) * r * 0.16;
        left
          ..moveTo(-r * 0.76, -r * 0.02)
          ..quadraticBezierTo(-r * 1.25, -r * 0.45, -r * 1.16, -r * 0.95 + s);
        right
          ..moveTo(r * 0.76, -r * 0.02)
          ..quadraticBezierTo(r * 1.25, -r * 0.45, r * 1.16, -r * 0.95 - s);
        break;
      case MascotPose.run:
        final swing = math.sin(t) * r * 0.45;
        left
          ..moveTo(-r * 0.76, r * 0.05)
          ..quadraticBezierTo(-r * 1.16, r * 0.15 + swing * 0.4, -r * 1.12, -r * 0.28 + swing);
        right
          ..moveTo(r * 0.76, r * 0.05)
          ..quadraticBezierTo(r * 1.16, r * 0.15 - swing * 0.4, r * 1.12, -r * 0.28 - swing);
        break;
      case MascotPose.eat:
        left
          ..moveTo(-r * 0.78, r * 0.06)
          ..quadraticBezierTo(-r * 1.18, r * 0.34, -r * 0.84, r * 0.48);
        right
          ..moveTo(r * 0.78, r * 0.08)
          ..quadraticBezierTo(r * 1.16, -r * 0.06 + wave * 0.3, r * 0.68, r * 0.20 + wave * 0.25);
        break;
      case MascotPose.think:
        left
          ..moveTo(-r * 0.78, r * 0.14)
          ..quadraticBezierTo(-r * 1.16, r * 0.42, -r * 0.94, r * 0.56);
        right
          ..moveTo(r * 0.76, r * 0.06)
          ..quadraticBezierTo(r * 1.24, -r * 0.18, r * 0.62, -r * 0.24);
        break;
      case MascotPose.happy:
        left
          ..moveTo(-r * 0.76, r * 0.05)
          ..quadraticBezierTo(-r * 1.18, -r * 0.16, -r * 1.22, -r * 0.48 + wave * 0.3);
        right
          ..moveTo(r * 0.76, r * 0.05)
          ..quadraticBezierTo(r * 1.18, -r * 0.16, r * 1.22, -r * 0.48 - wave * 0.3);
        break;
    }

    canvas.drawPath(left, p);
    canvas.drawPath(right, p);
  }

  void _drawHand(Canvas canvas, Offset c, double size, Paint p) {
    canvas.drawLine(c, c + Offset(-size * 0.7, -size * 0.6), p);
    canvas.drawLine(c, c + Offset(size * 0.1, -size * 0.9), p);
    canvas.drawLine(c, c + Offset(size * 0.7, -size * 0.4), p);
  }

  void _drawFace(Canvas canvas, double r, double t, bool blinking, Paint thinStroke) {
    final eyeY = coach == CoachId.stella ? r * 0.08 : -r * 0.06;
    final eyeOffset = coach == CoachId.kiko ? r * 0.26 : r * 0.22;

    if (coach == CoachId.kiko) {
      // Video 1 big white oval cartoon eyes + dark pupils + cheerful mouth!
      final eyeW = r * 0.30;
      final eyeH = blinking ? r * 0.06 : r * 0.40;
      final lookX = math.sin(t * 0.5) * r * 0.04;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(-eyeOffset * 0.78, eyeY), width: eyeW, height: eyeH),
        Paint()..color = Colors.white,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(eyeOffset * 0.78, eyeY), width: eyeW, height: eyeH),
        Paint()..color = Colors.white,
      );
      if (!blinking) {
        canvas.drawCircle(
          Offset(-eyeOffset * 0.78 + lookX, eyeY + r * 0.04),
          r * 0.09,
          Paint()..color = AppColors.ink,
        );
        canvas.drawCircle(
          Offset(eyeOffset * 0.78 + lookX, eyeY + r * 0.04),
          r * 0.09,
          Paint()..color = AppColors.ink,
        );
      }
      // Smile
      final smile = Path();
      if (pose == MascotPose.eat) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(0, eyeY + r * 0.38), width: r * 0.26, height: r * 0.22),
          Paint()..color = AppColors.ink,
        );
      } else {
        smile.moveTo(-r * 0.34, eyeY + r * 0.30);
        smile.quadraticBezierTo(0, eyeY + r * 0.58, r * 0.34, eyeY + r * 0.30);
        canvas.drawPath(
          smile,
          Paint()
            ..color = AppColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = (r * 0.085).clamp(2.2, 5.0)
            ..strokeCap = StrokeCap.round,
        );
      }
      return;
    }

    // Video 2 minimal cute faces (Stella, Wendy, Emily)
    final blushPaint = Paint()..color = Colors.white.withValues(alpha: 0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(-eyeOffset * 1.45, eyeY + r * 0.16), width: r * 0.20, height: r * 0.11),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(eyeOffset * 1.45, eyeY + r * 0.16), width: r * 0.20, height: r * 0.11),
      blushPaint,
    );

    if (coach == CoachId.stella || pose == MascotPose.stretch || blinking) {
      // Happy curved closed eyes (exact Video 2 Stella/Wendy vibe!)
      final le = Path()
        ..moveTo(-eyeOffset - r * 0.10, eyeY)
        ..quadraticBezierTo(-eyeOffset, eyeY - r * 0.14, -eyeOffset + r * 0.10, eyeY);
      final re = Path()
        ..moveTo(eyeOffset - r * 0.10, eyeY)
        ..quadraticBezierTo(eyeOffset, eyeY - r * 0.14, eyeOffset + r * 0.10, eyeY);
      canvas.drawPath(le, thinStroke);
      canvas.drawPath(re, thinStroke);
    } else {
      canvas.drawCircle(Offset(-eyeOffset, eyeY), r * 0.075, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(eyeOffset, eyeY), r * 0.075, Paint()..color = Colors.white);
      canvas.drawCircle(Offset(-eyeOffset, eyeY), r * 0.042, Paint()..color = AppColors.ink);
      canvas.drawCircle(Offset(eyeOffset, eyeY), r * 0.042, Paint()..color = AppColors.ink);
    }

    final mouth = Path()
      ..moveTo(-r * 0.14, eyeY + r * 0.18)
      ..quadraticBezierTo(0, eyeY + r * 0.32, r * 0.14, eyeY + r * 0.18);
    canvas.drawPath(mouth, thinStroke);
  }

  void _drawFoodSparkle(Canvas canvas, double r, double t) {
    final dy = math.sin(t * 2) * r * 0.06;
    final center = Offset(r * 0.72, r * 0.26 + dy);
    // Cute mini onigiri / rice bowl snack
    canvas.drawCircle(center, r * 0.22, Paint()..color = Colors.white);
    canvas.drawArc(
      Rect.fromCenter(center: center, width: r * 0.44, height: r * 0.42),
      0,
      math.pi,
      true,
      Paint()..color = AppColors.amber,
    );
    canvas.drawArc(
      Rect.fromCenter(center: center, width: r * 0.44, height: r * 0.42),
      0,
      math.pi,
      true,
      Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  void _drawSparkle(Canvas canvas, Offset c, double s, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - s)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MascotPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.coach != coach ||
      oldDelegate.pose != pose ||
      oldDelegate.colorOverride != colorOverride ||
      oldDelegate.rimColor != rimColor;
}

/// Small round coach avatar used in Top Bar, Chat Bot bubbles, and @mention chips.
class CoachAvatar extends StatelessWidget {
  final CoachId coach;
  final double size;
  final bool showBorder;

  const CoachAvatar({
    super.key,
    required this.coach,
    this.size = 42,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final profile = CoachProfile.byId(coach);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: profile.soft,
        shape: BoxShape.circle,
        border: showBorder
            ? Border.all(color: AppColors.canvas, width: 2.2)
            : null,
        boxShadow: [
          BoxShadow(
            color: profile.primary.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Center(
        child: AnimatedMascot(
          coach: coach,
          pose: MascotPose.happy,
          size: size * 0.96,
          showLegs: false,
          animate: false,
        ),
      ),
    );
  }
}
