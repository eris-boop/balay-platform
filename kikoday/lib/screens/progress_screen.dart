import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/mascot_painter.dart';
import 'coach_picker_screen.dart';
import 'settings_screen.dart';

/// Directly inspired by Video 2's iconic "YOUR ACHIVES" screen!
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final mealDone = store.todayMeals.length >= store.mealTarget;
    final runDone = store.runs.any((r) => r.completed);
    final noteDone = store.completedNotesCount >= 2;
    final groupDone = store.threads.any((t) => t.kind == ChatKind.group);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 118),
          physics: const BouncingScrollPhysics(),
          children: [
            // Header row: YOUR ACHIVES + Settings button
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('YOUR', style: AppText.display(size: 28, height: 0.98)),
                      Text('ACHIVES', style: AppText.display(size: 28, height: 0.98)),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CoachPickerScreen()),
                  ),
                  style: IconButton.styleFrom(backgroundColor: AppColors.purpleSoft),
                  icon: const Icon(Icons.face_retouching_natural_rounded, color: AppColors.purple),
                  tooltip: 'Ganti Coach',
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  ),
                  style: IconButton.styleFrom(backgroundColor: AppColors.softGray),
                  icon: const Icon(Icons.settings_rounded, color: AppColors.ink),
                  tooltip: 'Pengaturan',
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Score Level Card (exact Video 2 "Your score / LEVEL 2 / 84%")
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.softGray,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Skor kamu', style: AppText.label(size: 12, color: AppColors.inkMuted)),
                          const SizedBox(height: 3),
                          Text(
                            'LEVEL ${store.level}',
                            style: AppText.display(size: 22),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${store.levelPercent}%',
                            style: AppText.h2(size: 19, color: AppColors.ink),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.local_fire_department_rounded,
                                size: 13,
                                color: AppColors.amber,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                'Streak ${store.streakDays} hari',
                                style: AppText.label(size: 11, color: AppColors.purple),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: store.levelProgress,
                      minHeight: 9,
                      backgroundColor: Colors.white,
                      valueColor: const AlwaysStoppedAnimation(AppColors.purple),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Total ${store.xp} XP • ${100 - store.levelPercent} XP lagi ke LEVEL ${store.level + 1}',
                    style: AppText.label(size: 12, color: AppColors.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Featured Achievement Card (wide peeking mascot - Video 2 "FIRST TRAINING")
            _AchieveBannerCard(
              title: 'RUTIN\nLARINYA',
              subtitle: runDone
                  ? 'Selesai • ${store.totalRunKmCompleted.toStringAsFixed(1)} km total'
                  : 'Selesaikan 1 sesi lari',
              complete: runDone,
              coach: CoachId.wendy,
              bgColor: AppColors.softGray,
            ),
            const SizedBox(height: 12),

            // Two square peeking-mascot cards (Video 2 "DEVELOP GROWTH" & "STRETCH MASTER")
            Row(
              children: [
                Expanded(
                  child: _AchieveSquareCard(
                    title: 'JAGO\nCATAT',
                    status: noteDone
                        ? 'Selesai (${store.completedNotesCount})'
                        : '${store.completedNotesCount}/2 catatan',
                    complete: noteDone,
                    coach: CoachId.stella,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _AchieveSquareCard(
                    title: 'POLA\nMAKAN',
                    status: mealDone
                        ? 'Target tercapai!'
                        : '${store.todayMeals.length}/${store.mealTarget} hari ini',
                    complete: mealDone,
                    coach: CoachId.emily,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            _AchieveBannerCard(
              title: 'ADMIN\nGRUP SERU',
              subtitle: groupDone
                  ? 'Aktif • ${store.friends.length} teman terhubung'
                  : 'Buat grup bareng teman & tag bot',
              complete: groupDone,
              coach: CoachId.kiko,
              bgColor: AppColors.purpleSoft,
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _AchieveSquareCard(
                    title: 'JAGA\nGULA',
                    status: store.todaySugar <= store.sugarTarget
                        ? 'Aman (${store.todaySugar}/${store.sugarTarget}g)'
                        : 'Lewat (${store.todaySugar}g)',
                    complete: store.todayMeals.isNotEmpty && store.todaySugar <= store.sugarTarget,
                    coach: CoachId.emily,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _AchieveSquareCard(
                    title: 'MODE\nFOKUS',
                    status: '${store.focusMinutesToday} mnt hari ini',
                    complete: store.focusMinutesToday >= 25,
                    coach: CoachId.wendy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Weekly Activity sparkline chart (inspired by "Collection." Dashboard!)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
              decoration: BoxDecoration(
                color: AppColors.pearl,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('AKTIVITAS MINGGU INI', style: AppText.display(size: 14)),
                      Text(
                        '${store.friends.length} teman',
                        style: AppText.label(size: 12, color: AppColors.purple),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedSparkline(
                    values: [
                      28,
                      44,
                      36,
                      62,
                      54,
                      (36 + store.todayMeals.length * 14 + store.completedNotesCount * 10 + store.waterGlasses * 3).toDouble(),
                    ],
                    lineColor: AppColors.purple,
                    height: 82,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('Sen', style: TextStyle(fontSize: 11, color: AppColors.inkMuted)),
                      Text('Sel', style: TextStyle(fontSize: 11, color: AppColors.inkMuted)),
                      Text('Rab', style: TextStyle(fontSize: 11, color: AppColors.inkMuted)),
                      Text('Kam', style: TextStyle(fontSize: 11, color: AppColors.inkMuted)),
                      Text('Jum', style: TextStyle(fontSize: 11, color: AppColors.inkMuted)),
                      Text('Hari ini', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.ink)),
                    ],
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

class _AchieveBannerCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool complete;
  final CoachId coach;
  final Color bgColor;

  const _AchieveBannerCard({
    required this.title,
    required this.subtitle,
    required this.complete,
    required this.coach,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 128,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 128, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: AppText.display(size: 18, height: 1.02)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      complete ? Icons.check_rounded : Icons.hourglass_bottom_rounded,
                      size: 15,
                      color: complete ? AppColors.mintDeep : AppColors.inkMuted,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label(
                          size: 12,
                          weight: FontWeight.w700,
                          color: complete ? AppColors.mintDeep : AppColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: -4,
            bottom: -18,
            child: AnimatedMascot(
              coach: coach,
              pose: complete ? MascotPose.happy : MascotPose.peek,
              size: 120,
              showLegs: false,
            ),
          ),
        ],
      ),
    );
  }
}

class _AchieveSquareCard extends StatelessWidget {
  final String title;
  final String status;
  final bool complete;
  final CoachId coach;

  const _AchieveSquareCard({
    required this.title,
    required this.status,
    required this.complete,
    required this.coach,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 162,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.softGray,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.display(size: 16, height: 1.02)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      complete ? Icons.check_circle_rounded : Icons.schedule_rounded,
                      size: 14,
                      color: complete ? AppColors.mintDeep : AppColors.inkMuted,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label(
                          size: 11,
                          color: complete ? AppColors.mintDeep : AppColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: -4,
            bottom: -18,
            child: AnimatedMascot(
              coach: coach,
              pose: complete ? MascotPose.wave : MascotPose.peek,
              size: 98,
              showLegs: false,
            ),
          ),
        ],
      ),
    );
  }
}
