import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'motion_art.dart';

/// Smooth animated multi-arc Donut Chart for Calories, Carbs, Protein, and Fat!
class AnimatedMacroDonut extends StatelessWidget {
  final int calories;
  final int carbsG;
  final int proteinG;
  final int fatG;
  final double size;

  const AnimatedMacroDonut({
    super.key,
    required this.calories,
    required this.carbsG,
    required this.proteinG,
    required this.fatG,
    this.size = 128,
  });

  @override
  Widget build(BuildContext context) {
    final total = (carbsG + proteinG + fatG).clamp(1, 9999);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 780),
        curve: Curves.easeOutCubic,
        builder: (_, p, _) => Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: _DonutPainter(
                carbFrac: (carbsG / total) * p,
                proteinFrac: (proteinG / total) * p,
                fatFrac: (fatG / total) * p,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${(calories * p).round()}',
                  style: AppText.stat(size: size * 0.21, color: Editorial.ink),
                ),
                Text(
                  'kkal',
                  style: AppText.label(size: size * 0.095, color: AppColors.inkMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final double carbFrac;
  final double proteinFrac;
  final double fatFrac;

  _DonutPainter({
    required this.carbFrac,
    required this.proteinFrac,
    required this.fatFrac,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strokeW = size.width * 0.115;
    final rect = Rect.fromLTWH(strokeW / 2, strokeW / 2, size.width - strokeW, size.height - strokeW);

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = AppColors.softGray
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );

    const gap = 0.08;
    double start = -math.pi / 2;
    void seg(double frac, Color c) {
      if (frac <= 0.01) return;
      final sweep = (frac * math.pi * 2 - gap).clamp(0.02, math.pi * 2);
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round,
      );
      start += frac * math.pi * 2;
    }

    seg(carbFrac, Editorial.amber);
    seg(proteinFrac, Editorial.mint);
    seg(fatFrac, Editorial.orchid);
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.carbFrac != carbFrac || old.proteinFrac != proteinFrac || old.fatFrac != fatFrac;
}

/// Live sloshing sine-wave water sphere that rises as you log water glasses!
class AnimatedWaterTank extends StatefulWidget {
  final double fillRatio; // 0..1
  final String label;
  final double size;

  const AnimatedWaterTank({
    super.key,
    required this.fillRatio,
    required this.label,
    this.size = 74,
  });

  @override
  State<AnimatedWaterTank> createState() => _AnimatedWaterTankState();
}

class _AnimatedWaterTankState extends State<AnimatedWaterTank>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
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
        builder: (_, _) => Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(widget.size, widget.size),
              painter: _WaterTankPainter(
                fill: widget.fillRatio.clamp(0.05, 0.98),
                phase: _ctrl.value * math.pi * 2,
              ),
            ),
            Text(
              widget.label,
              style: AppText.label(
                size: widget.size * 0.21,
                weight: FontWeight.w800,
                color: widget.fillRatio > 0.55 ? Colors.white : AppColors.skyDeep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaterTankPainter extends CustomPainter {
  final double fill;
  final double phase;

  _WaterTankPainter({required this.fill, required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final clip = Path()..addOval(rect);
    canvas.save();
    canvas.clipPath(clip);
    canvas.drawRect(rect, Paint()..color = AppColors.skySoft);

    final baseY = size.height * (1.0 - fill);
    void drawWave(double offsetPhase, double amp, Color c) {
      final p = Path()..moveTo(0, size.height);
      for (double x = 0; x <= size.width; x += 2) {
        final y = baseY + math.sin((x / size.width) * math.pi * 2 + phase + offsetPhase) * amp;
        p.lineTo(x, y);
      }
      p.lineTo(size.width, size.height);
      p.close();
      canvas.drawPath(p, Paint()..color = c);
    }

    drawWave(1.6, 3.8, const Color(0xFF8FD6FA).withValues(alpha: 0.72));
    drawWave(0.0, 4.4, const Color(0xFF2EA9E5));
    canvas.restore();

    canvas.drawOval(
      rect.deflate(1.2),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
  }

  @override
  bool shouldRepaint(covariant _WaterTankPainter old) =>
      old.fill != fill || old.phase != phase;
}

/// Sleek animated scanning beam while Nutrition Analyzer computes calories & carbs!
class ShimmerScanBar extends StatefulWidget {
  final String label;
  const ShimmerScanBar({super.key, this.label = 'Menghitung kalori & nutrisi...'});

  @override
  State<ShimmerScanBar> createState() => _ShimmerScanBarState();
}

class _ShimmerScanBarState extends State<ShimmerScanBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Editorial.periwinkleSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AiRibbonOrb(size: 28, active: true),
              const SizedBox(width: 10),
              Text(widget.label, style: AppText.label(size: 12.5, color: Editorial.ink, weight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 7,
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, _) => Stack(
                  children: [
                    Container(color: Colors.white),
                    FractionallySizedBox(
                      widthFactor: 0.42,
                      alignment: Alignment(-1.4 + _ctrl.value * 2.8, 0),
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Editorial.periwinkle, Editorial.orange, Editorial.orchid],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Animated macro pill bar (Carbs / Protein / Fat).
class AnimatedMacroBar extends StatelessWidget {
  final String label;
  final int grams;
  final int target;
  final Color color;

  const AnimatedMacroBar({
    super.key,
    required this.label,
    required this.grams,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (grams / target.clamp(1, 999)).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppText.label(size: 11, color: AppColors.inkMuted)),
            Text('${grams}g / ${target}g', style: AppText.label(size: 11, weight: FontWeight.w800, color: Editorial.ink)),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: pct),
            duration: const Duration(milliseconds: 580),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 7,
              backgroundColor: AppColors.softGray,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ],
    );
  }
}

/// Elastic pop checkmark circle when ticking daily habits.
class BouncyCheck extends StatelessWidget {
  final bool checked;
  final Color activeColor;
  final VoidCallback onTap;

  const BouncyCheck({
    super.key,
    required this.checked,
    required this.onTap,
    this.activeColor = Editorial.ink,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedScale(
        scale: checked ? 1.0 : 0.94,
        duration: const Duration(milliseconds: 240),
        curve: Curves.elasticOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: checked ? activeColor : AppColors.softGray,
            shape: BoxShape.circle,
            border: checked ? null : Border.all(color: AppColors.divider, width: 1.4),
          ),
          child: checked ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
        ),
      ),
    );
  }
}

/// Animated semicircular WHO Sugar Gauge (grams + teaspoons, mint → amber → coral!).
class AnimatedSugarGauge extends StatelessWidget {
  final int sugarG;
  final int targetG;
  final double size;

  const AnimatedSugarGauge({
    super.key,
    required this.sugarG,
    required this.targetG,
    this.size = 128,
  });

  @override
  Widget build(BuildContext context) {
    final safeTarget = targetG.clamp(10, 100);
    final rawRatio = sugarG / safeTarget;
    final clamped = rawRatio.clamp(0.0, 1.0);
    final Color statusColor = rawRatio >= 1.0
        ? AppColors.danger
        : rawRatio >= 0.72
            ? Editorial.amber
            : Editorial.mint;
    final tsp = (sugarG / 4.2);

    return SizedBox(
      width: size,
      height: size * 0.72,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: clamped),
        duration: const Duration(milliseconds: 750),
        curve: Curves.easeOutCubic,
        builder: (_, p, _) => Stack(
          alignment: Alignment.bottomCenter,
          children: [
            CustomPaint(
              size: Size(size, size * 0.72),
              painter: _SugarArcPainter(progress: p, color: statusColor),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${sugarG}g',
                    style: AppText.stat(size: size * 0.21, color: Editorial.ink),
                  ),
                  Text(
                    '~${tsp.toStringAsFixed(1)} sdt',
                    style: AppText.label(
                      size: size * 0.088,
                      weight: FontWeight.w800,
                      color: rawRatio >= 0.72 ? statusColor : AppColors.inkMuted,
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

class _SugarArcPainter extends CustomPainter {
  final double progress;
  final Color color;

  _SugarArcPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final strokeW = size.width * 0.11;
    final radius = (size.width - strokeW) / 2;
    final center = Offset(size.width / 2, size.height - strokeW * 0.45);
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = AppColors.softGray
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );

    final sweep = (progress * math.pi).clamp(0.02, math.pi);
    canvas.drawArc(
      rect,
      math.pi,
      sweep,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round,
    );

    // Glowing indicator tip dot
    final angle = math.pi + sweep;
    final tip = Offset(center.dx + math.cos(angle) * radius, center.dy + math.sin(angle) * radius);
    canvas.drawCircle(tip, strokeW * 0.56, Paint()..color = color.withValues(alpha: 0.26));
    canvas.drawCircle(tip, strokeW * 0.34, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _SugarArcPainter old) =>
      old.progress != progress || old.color != color;
}

/// Smooth rolling integer counter for KPIs (XP, minutes, calories, sugar).
class AnimatedCountText extends StatelessWidget {
  final int value;
  final String prefix;
  final String suffix;
  final TextStyle style;
  final Duration duration;

  const AnimatedCountText({
    super.key,
    required this.value,
    this.prefix = '',
    this.suffix = '',
    required this.style,
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('$prefix${v.round()}$suffix', style: style),
    );
  }
}

/// Gentle pulsing indicator badge for live warnings or active timers.
class PulseBadge extends StatefulWidget {
  final String text;
  final Color bg;
  final Color fg;

  const PulseBadge({super.key, required this.text, required this.bg, required this.fg});

  @override
  State<PulseBadge> createState() => _PulseBadgeState();
}

class _PulseBadgeState extends State<PulseBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
      ..repeat(reverse: true);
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
      builder: (_, _) => Transform.scale(
        scale: 0.96 + _ctrl.value * 0.05,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: widget.bg, borderRadius: BorderRadius.circular(999)),
          child: Text(
            widget.text,
            style: AppText.label(size: 10.5, weight: FontWeight.w800, color: widget.fg),
          ),
        ),
      ),
    );
  }
}
