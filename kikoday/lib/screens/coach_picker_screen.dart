import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/mascot_painter.dart';

/// Directly inspired by Video 2's iconic "PLEASE CHOOSE THE COACH" carousel!
class CoachPickerScreen extends StatefulWidget {
  const CoachPickerScreen({super.key});

  @override
  State<CoachPickerScreen> createState() => _CoachPickerScreenState();
}

class _CoachPickerScreenState extends State<CoachPickerScreen> {
  late PageController _pageCtrl;
  int _index = 0;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final store = AppStoreScope.of(context);
      _index = CoachProfile.all.indexWhere((c) => c.id == store.activeCoachId);
      if (_index < 0) _index = 0;
      _pageCtrl = PageController(initialPage: _index);
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final coach = CoachProfile.all[_index];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: #01   KIKO   X
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    coach.code,
                    style: AppText.label(size: 13, weight: FontWeight.w800, color: AppColors.inkMuted),
                  ),
                  Text(
                    coach.name,
                    style: AppText.display(size: 17, letterSpacing: 0.4),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.ink),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Chunky stacked poster title with pastel tag pill beside "THE" (zero overlap!)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Text(
                    'PLEASE',
                    style: AppText.display(size: 38, height: 0.96, letterSpacing: -0.6),
                  ),
                  Text(
                    'CHOOSE',
                    style: AppText.display(size: 38, height: 0.96, letterSpacing: -0.6),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(width: 24),
                      Text(
                        'THE',
                        style: AppText.display(size: 38, height: 0.96, letterSpacing: -0.6),
                      ),
                      const SizedBox(width: 10),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                        decoration: BoxDecoration(
                          color: coach.soft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          coach.tag,
                          style: AppText.label(
                            size: 12,
                            weight: FontWeight.w800,
                            color: coach.deep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'COACH',
                    style: AppText.display(size: 38, height: 0.96, letterSpacing: -0.6),
                  ),
                ],
              ),
            ),
            // Mascot carousel
            Expanded(
              child: PageView.builder(
                controller: _pageCtrl,
                itemCount: CoachProfile.all.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (ctx, i) {
                  final item = CoachProfile.all[i];
                  return AnimatedBuilder(
                    animation: _pageCtrl,
                    builder: (_, child) {
                      double delta = 0;
                      if (_pageCtrl.position.haveDimensions) {
                        delta = (_pageCtrl.page ?? _index.toDouble()) - i;
                      } else {
                        delta = (_index - i).toDouble();
                      }
                      final scale = (1 - delta.abs() * 0.22).clamp(0.75, 1.0);
                      final tilt = (delta * -0.14).clamp(-0.2, 0.2);
                      return Transform.scale(
                        scale: scale,
                        child: Transform.rotate(angle: tilt, child: child),
                      );
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            PulseHalo(color: item.primary, size: 230),
                            AnimatedMascot(
                              coach: item.id,
                              pose: item.id == CoachId.stella
                                  ? MascotPose.stretch
                                  : item.id == CoachId.wendy
                                      ? MascotPose.eat
                                      : item.id == CoachId.emily
                                          ? MascotPose.happy
                                          : MascotPose.wave,
                              size: 210,
                              showShadow: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(item.roleTitle, style: AppText.h2(size: 16)),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 38),
                          child: Text(
                            item.greeting,
                            textAlign: TextAlign.center,
                            style: AppText.body(size: 13, color: AppColors.inkMuted),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            // Page dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(CoachProfile.all.length, (i) {
                final active = i == _index;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: active ? coach.primary : AppColors.divider,
                    borderRadius: BorderRadius.circular(999),
                  ),
                );
              }),
            ),
            const SizedBox(height: 22),
            // Select button
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
              child: BlackPillButton(
                label: store.activeCoachId == coach.id
                    ? 'Dipakai • ${coach.name}'
                    : 'Pilih ${coach.name}',
                onPressed: () {
                  store.selectCoach(coach.id);
                  Navigator.of(context).pop(coach.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${coach.name} sekarang jadi bot & coach aktifmu! Tag @${coach.handle} di chat.',
                      ),
                    ),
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
