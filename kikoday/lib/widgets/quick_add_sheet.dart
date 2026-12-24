import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../screens/activity_screen.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/common_ui.dart';

void showQuickAddSheet({
  required BuildContext context,
  required AppStore store,
  required ValueChanged<String> onOpenChatThread,
}) {
  final coach = store.activeCoach;
  showMascotSheet(
    context: context,
    coach: store.activeCoachId,
    pose: MascotPose.wave,
    title: 'AKSI CEPAT',
    subtitle: 'Mau catat apa bareng ${coach.name} sekarang?',
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _QuickTile(
                color: AppColors.mint,
                icon: Icons.restaurant_rounded,
                title: 'Catat Makan',
                subtitle: '${store.todayMeals.length}/${store.mealTarget} hari ini',
                onTap: () {
                  Navigator.of(context).pop();
                  showLogMealSheet(context, store);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickTile(
                color: AppColors.sky,
                icon: Icons.sticky_note_2_rounded,
                title: 'Catatan Baru',
                subtitle: '${store.pendingNotesCount} belum selesai',
                onTap: () {
                  Navigator.of(context).pop();
                  showAddNoteSheet(context, store);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuickTile(
                color: AppColors.lime,
                icon: Icons.directions_run_rounded,
                title: 'Jadwal Lari',
                subtitle: store.nextRun?.timeLabel ?? 'Atur sekarang',
                onTap: () {
                  Navigator.of(context).pop();
                  showAddRunSheet(context, store);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickTile(
                color: AppColors.pink,
                icon: Icons.smart_toy_rounded,
                title: 'Tanya @${coach.handle}',
                subtitle: 'Bot asisten pintar',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenChatThread(store.botThread.id);
                },
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _QuickTile extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickTile({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: AppColors.ink, size: 22),
              ),
              const SizedBox(height: 12),
              Text(title, style: AppText.h2(size: 15)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppText.label(size: 11, color: AppColors.ink.withValues(alpha: 0.72)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

