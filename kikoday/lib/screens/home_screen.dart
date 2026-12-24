import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/macro_animations.dart';
import '../widgets/mascot_painter.dart';
import '../widgets/motion_art.dart';
import 'activity_screen.dart';
import 'coach_picker_screen.dart';
import 'focus_screen.dart';
import 'run_timer_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onNavigateTab;
  final ValueChanged<int> onOpenActivitySubTab;
  final VoidCallback onOpenQuickAdd;
  final ValueChanged<String> onOpenChatThread;
  final VoidCallback? onOpenFocus;

  const HomeScreen({
    super.key,
    required this.onNavigateTab,
    required this.onOpenActivitySubTab,
    required this.onOpenQuickAdd,
    required this.onOpenChatThread,
    this.onOpenFocus,
  });

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final meals = store.todayMeals;
    final nextRun = store.nextRun;
    final pendingNotes = store.notes.where((n) => !n.done).toList();
    final topNotes = [...pendingNotes, ...store.notes.where((n) => n.done)];

    final scheduleItems = <_HomeScheduleEntry>[];
    if (nextRun != null) {
      scheduleItems.add(_HomeScheduleEntry(
        title: nextRun.title,
        subtitle: '${nextRun.dayLabel} • ${nextRun.location} • ${nextRun.targetKm} km',
        trailing: nextRun.timeLabel,
        icon: Icons.directions_run_rounded,
        checked: nextRun.completed,
        onTap: () => Navigator.of(context).push(balayRoute(RunTimerScreen(run: nextRun))),
        onCheck: () => store.toggleRunCompleted(nextRun.id),
      ));
    }
    for (final slot in store.mealSchedule.take(2)) {
      final done = store.hasMealTypeToday(slot.type);
      scheduleItems.add(_HomeScheduleEntry(
        title: slot.type.label,
        subtitle: slot.menuHint.isEmpty ? 'Jadwal makan rutin' : slot.menuHint,
        trailing: done ? 'Selesai' : slot.timeLabel,
        icon: Icons.restaurant_rounded,
        checked: done,
        onTap: () => onOpenActivitySubTab(1),
        onCheck: () {
          if (!done) {
            store.logMeal(type: slot.type, name: slot.menuHint.isEmpty ? slot.type.label : slot.menuHint);
            if (store.todayMeals.length == store.mealTarget) {
              showCongratsDialog(
                context,
                title: 'Target Makan Tercapai!',
                message: 'Keren banget! Kamu sudah makan ${store.todayMeals.length}x hari ini.',
              );
            }
          }
        },
      ));
    }
    for (final note in topNotes.take(2)) {
      scheduleItems.add(_HomeScheduleEntry(
        title: note.title,
        subtitle: note.detail.isEmpty ? note.category.label : note.detail,
        trailing: note.timeLabel.isEmpty ? note.category.label : note.timeLabel,
        icon: Icons.sticky_note_2_rounded,
        checked: note.done,
        onTap: () => onOpenActivitySubTab(0),
        onCheck: () => store.toggleNote(note.id),
      ));
    }

    const dayLabels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));

    return Scaffold(
      backgroundColor: AppColors.pearl,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.purple,
          onRefresh: () => store.refreshCloudState(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              // Clean airy header ("balay." + greeting + bell + coach avatar)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Halo kembali,',
                              style: AppText.label(size: 12, color: AppColors.inkMuted),
                            ),
                            Text(
                              store.userName.isEmpty ? 'TEMAN BALAY' : store.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.display(size: 20),
                            ),
                          ],
                        ),
                      ),
                      SpringTap(
                        onTap: () => _showRemindersSheet(context, store),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.canvas,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.divider),
                            boxShadow: AppShadows.softCard,
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Icon(Icons.notifications_none_rounded, size: 22, color: AppColors.ink),
                              if (store.pendingNotesCount > 0 || store.friendRequests.isNotEmpty)
                                Positioned(
                                  right: 10,
                                  top: 10,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(color: AppColors.pinkHot, shape: BoxShape.circle),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SpringTap(
                        onTap: () => Navigator.of(context).push(balayRoute(const CoachPickerScreen())),
                        child: CoachAvatar(coach: store.activeCoachId, size: 44),
                      ),
                    ],
                  ),
                ),
              ),

              // Image 2 "Daily Challenge" lavender banner + spinning 3D glossy flower + "Your Plan" asymmetric bento!
              SliverToBoxAdapter(
                child: StaggeredEntrance(
                  index: 0,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Column(
                      children: [
                        SpringTap(
                          onTap: () => onOpenChatThread(store.botThread.id),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
                            decoration: BoxDecoration(
                              color: Editorial.lavender,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('balay.', style: AppText.brand(size: 26, color: Editorial.ink)),
                                      const SizedBox(height: 2),
                                      Text('Daily\nChallenge', style: AppText.display(size: 25, height: 0.98)),
                                      const SizedBox(height: 6),
                                      Text(
                                        'LV ${store.level} • ${store.pendingNotesCount} aktivitas tersisa',
                                        style: AppText.label(size: 11.5, color: Editorial.ink.withValues(alpha: 0.72)),
                                      ),
                                    ],
                                  ),
                                ),
                                const SpinningFlower3D(size: 102),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Asymmetric "Your Plan" Bento (tall Amber left + Periwinkle right + Pink mini pill!)
                        SizedBox(
                          height: 178,
                          child: Row(
                            children: [
                              Expanded(
                                child: SpringTap(
                                  onTap: () => onNavigateTab(1),
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Editorial.amber,
                                      borderRadius: BorderRadius.circular(28),
                                    ),
                                    child: Stack(
                                      children: [
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('Kalender', style: AppText.label(size: 11, color: Editorial.ink.withValues(alpha: 0.65))),
                                            const SizedBox(height: 2),
                                            Text(
                                              nextRun?.title ?? 'Atur Jadwal',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppText.h2(size: 18),
                                            ),
                                            const Spacer(),
                                            Text(
                                              '${store.events.length} agenda tersimpan',
                                              style: AppText.label(size: 11, color: Editorial.ink.withValues(alpha: 0.72)),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              nextRun != null ? '${nextRun.dayLabel} • ${nextRun.timeLabel}' : 'Tap buka kalender',
                                              style: AppText.body(size: 12, weight: FontWeight.w800),
                                            ),
                                          ],
                                        ),
                                        const Positioned(right: -4, top: 44, child: SwingBell3D(size: 54, badge: 1)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: SpringTap(
                                        onTap: () => onNavigateTab(2),
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: Editorial.periwinkle,
                                            borderRadius: BorderRadius.circular(26),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text('Bahasa', style: AppText.label(size: 11, color: Editorial.ink.withValues(alpha: 0.7))),
                                                  const Icon(Icons.school_rounded, size: 18, color: Editorial.ink),
                                                ],
                                              ),
                                              Text('EN • DE\nJA • ZH', style: AppText.display(size: 16, height: 1.05)),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    SpringTap(
                                      onTap: () => onOpenChatThread(store.botThread.id),
                                      child: Container(
                                        height: 52,
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(horizontal: 14),
                                        decoration: BoxDecoration(
                                          color: Editorial.pink,
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('Tanya @balay', style: AppText.label(size: 12, weight: FontWeight.w800, color: Colors.white)),
                                            const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 4-Tile Quick Action Icon Strip (exact Ohayo / Lesson collage style!)
              SliverToBoxAdapter(
                child: StaggeredEntrance(
                  index: 1,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.divider),
                        boxShadow: AppShadows.softCard,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _QuickIconBtn(
                            color: AppColors.mintSoft,
                            iconColor: AppColors.mintDeep,
                            icon: Icons.restaurant_rounded,
                            label: 'Makan',
                            onTap: () => showLogMealSheet(context, store),
                          ),
                          _QuickIconBtn(
                            color: AppColors.skySoft,
                            iconColor: AppColors.skyDeep,
                            icon: Icons.edit_note_rounded,
                            label: 'Catatan',
                            onTap: () => showAddNoteSheet(context, store),
                          ),
                          _QuickIconBtn(
                            color: AppColors.orangeSoft,
                            iconColor: const Color(0xFFD97706),
                            icon: Icons.directions_run_rounded,
                            label: 'Lari',
                            onTap: () => showAddRunSheet(context, store),
                          ),
                          _QuickIconBtn(
                            color: AppColors.purpleSoft,
                            iconColor: AppColors.purple,
                            icon: Icons.timer_rounded,
                            label: 'Fokus',
                            onTap: onOpenFocus ?? () => Navigator.of(context).push(balayRoute(const FocusScreen())),
                          ),
                          _QuickIconBtn(
                            color: AppColors.pinkSoft,
                            iconColor: AppColors.pinkDeep,
                            icon: Icons.group_add_rounded,
                            label: 'Teman',
                            onTap: () => onNavigateTab(3),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Weekly Day Strip + Cute Mood Check-in Faces (exact top-right collage screen!)
              SliverToBoxAdapter(
                child: StaggeredEntrance(
                  index: 2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: AppColors.divider),
                        boxShadow: AppShadows.softCard,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Mood Minggu Ini', style: AppText.h2(size: 14)),
                              Text(
                                'Tap buat ubah',
                                style: AppText.label(size: 11, color: AppColors.inkLight),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: List.generate(6, (i) {
                              final date = monday.add(Duration(days: i));
                              final active = i == store.selectedDayIndex;
                              final mood = store.moodLevels[i];
                              return SpringTap(
                                onTap: () => store.setDayMood(i, (mood + 1) % 5),
                                child: Column(
                                  children: [
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 220),
                                      width: 44,
                                      padding: const EdgeInsets.symmetric(vertical: 7),
                                      decoration: BoxDecoration(
                                        color: active ? AppColors.orange : Colors.transparent,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            dayLabels[i],
                                            style: AppText.label(
                                              size: 10,
                                              color: active ? Colors.white.withValues(alpha: 0.9) : AppColors.inkMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            '${date.day}',
                                            style: AppText.body(
                                              size: 14,
                                              weight: FontWeight.w800,
                                              color: active ? Colors.white : AppColors.ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    MoodFace(level: mood, selected: active, size: 34),
                                  ],
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // "Daily check-in" 2x2 ultra-clean white metric cards (exact top-right collage!)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Text('Daily check-in', style: AppText.h2(size: 17)),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: StaggeredEntrance(
                              index: 3,
                              child: _CheckInTile(
                                icon: Icons.restaurant_rounded,
                                iconBg: AppColors.mintSoft,
                                iconColor: AppColors.mintDeep,
                                label: 'Makan',
                                value: '${meals.length}/${store.mealTarget} kali',
                                sub: store.todayCarbs > 0
                                    ? '${store.todayCalories} kkal • ${store.todayCarbs}g K'
                                    : '${store.todayCalories} kkal',
                                progress: (meals.length / store.mealTarget).clamp(0.0, 1.0),
                                barColor: AppColors.mint,
                                onTap: () => onOpenActivitySubTab(1),
                                actionLabel: '+1',
                                onAction: () {
                                  final t = MealType.values[meals.length.clamp(0, MealType.values.length - 1)];
                                  store.logMeal(type: t, name: t.label);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: StaggeredEntrance(
                              index: 4,
                              child: _CheckInTile(
                                icon: Icons.water_drop_rounded,
                                iconBg: AppColors.skySoft,
                                iconColor: AppColors.skyDeep,
                                label: 'Air putih',
                                value: '${store.waterGlasses}/${store.waterTarget} gls',
                                sub: '${store.waterGlasses * 250} ml',
                                progress: (store.waterGlasses / store.waterTarget).clamp(0.0, 1.0),
                                barColor: AppColors.sky,
                                onTap: () => onOpenActivitySubTab(1),
                                actionLabel: '+1',
                                onAction: () => store.changeWater(1),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: StaggeredEntrance(
                              index: 5,
                              child: _CheckInTile(
                                icon: Icons.sticky_note_2_rounded,
                                iconBg: AppColors.purpleSoft,
                                iconColor: AppColors.purple,
                                label: 'Catatan',
                                value: '${store.completedNotesCount}/${store.notes.length}',
                                sub: '${store.pendingNotesCount} belum',
                                progress: store.notes.isEmpty
                                    ? 0
                                    : (store.completedNotesCount / store.notes.length).clamp(0.0, 1.0),
                                barColor: AppColors.purple,
                                onTap: () => onOpenActivitySubTab(0),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: StaggeredEntrance(
                              index: 6,
                              child: _CheckInTile(
                                icon: Icons.directions_run_rounded,
                                iconBg: AppColors.orangeSoft,
                                iconColor: const Color(0xFFD97706),
                                label: 'Lari',
                                value: nextRun?.timeLabel ?? 'Bebas',
                                sub: nextRun != null ? '${nextRun.targetKm} km' : 'Atur jadwal',
                                progress: store.runs.isEmpty
                                    ? 0
                                    : (store.runs.where((r) => r.completed).length / store.runs.length).clamp(0.0, 1.0),
                                barColor: AppColors.orange,
                                onTap: () => onOpenActivitySubTab(2),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Sugar WHO Gauge + Focus Minutes Banner
                      Row(
                        children: [
                          Expanded(
                            child: StaggeredEntrance(
                              index: 7,
                              child: SpringTap(
                                onTap: () => onOpenActivitySubTab(1),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.canvas,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                      color: store.todaySugar > store.sugarTarget
                                          ? AppColors.danger.withValues(alpha: 0.45)
                                          : AppColors.divider,
                                    ),
                                    boxShadow: AppShadows.softCard,
                                  ),
                                  child: Row(
                                    children: [
                                      AnimatedSugarGauge(
                                        sugarG: store.todaySugar,
                                        targetG: store.sugarTarget,
                                        size: 62,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('Gula', style: AppText.label(size: 11, color: AppColors.inkMuted)),
                                            Text(
                                              '${store.todaySugar}/${store.sugarTarget}g',
                                              style: AppText.h2(size: 14),
                                            ),
                                            Text(
                                              store.todaySugar > store.sugarTarget ? 'Berlebih!' : 'Aman WHO',
                                              style: AppText.label(
                                                size: 10,
                                                weight: FontWeight.w800,
                                                color: store.todaySugar > store.sugarTarget
                                                    ? AppColors.danger
                                                    : AppColors.mintDeep,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: StaggeredEntrance(
                              index: 8,
                              child: SpringTap(
                                onTap: onOpenFocus ?? () => Navigator.of(context).push(balayRoute(const FocusScreen())),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Editorial.ink,
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: AppShadows.softCard,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: Editorial.amber.withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        child: const Icon(Icons.timer_rounded, color: Editorial.amber, size: 22),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text('Fokus', style: AppText.label(size: 11, color: Colors.white60)),
                                            AnimatedCountText(
                                              value: store.focusMinutesToday,
                                              suffix: ' mnt',
                                              style: AppText.h2(size: 15, color: Colors.white),
                                            ),
                                            Text('Mulai timer', style: AppText.label(size: 10, color: Editorial.amber)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Daily Micro-Habits Tracker Card (Streaks!)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: AppColors.divider),
                      boxShadow: AppShadows.softCard,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('KEBIASAAN HARIAN', style: AppText.display(size: 14)),
                            SpringTap(
                              onTap: () => _showAddHabitDialog(context, store),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppColors.purpleSoft,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '+ Tambah',
                                  style: AppText.label(size: 11, weight: FontWeight.w800, color: AppColors.purple),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (store.habits.isEmpty)
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _HabitPresetChip('Tanpa minuman manis', 'sugar', '#FF9F68', store),
                              _HabitPresetChip('Baca 10 halaman', 'book', '#B8B0FF', store),
                              _HabitPresetChip('Jalan 5.000 langkah', 'walk', '#7BE2BA', store),
                              _HabitPresetChip('Stretching 10 mnt', 'stretch', '#98DCF5', store),
                            ],
                          )
                        else
                          ...store.habits.map((h) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    BouncyCheck(
                                      checked: h.doneToday,
                                      activeColor: AppColors.purple,
                                      onTap: () => store.toggleHabit(h.id),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: h.color.withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(h.icon, size: 17, color: Editorial.ink),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        h.title,
                                        style: AppText.body(
                                          size: 13.5,
                                          weight: FontWeight.w700,
                                          color: h.doneToday ? AppColors.inkLight : Editorial.ink,
                                        ).copyWith(
                                          decoration: h.doneToday ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.amberSoft,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.local_fire_department_rounded, size: 12, color: AppColors.amberDeep),
                                          const SizedBox(width: 2),
                                          Text('${h.streak}', style: AppText.label(size: 10.5, weight: FontWeight.w800, color: AppColors.amberDeep)),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => store.deleteHabit(h.id),
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.inkLight),
                                    ),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ),
              ),

              // Animated Purple Sparkline Card (exact "Collection." Dashboard curve!)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: AppColors.divider),
                      boxShadow: AppShadows.softCard,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Skor Aktivitas', style: AppText.label(size: 12, color: AppColors.inkMuted)),
                                Text('${store.xp} XP', style: AppText.stat(size: 25)),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.mintSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Streak ${store.streakDays} hr',
                                style: AppText.label(size: 11, weight: FontWeight.w800, color: AppColors.mintDeep),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        AnimatedSparkline(
                          values: [
                            35,
                            48,
                            42,
                            68,
                            59,
                            (45 + store.todayMeals.length * 14 + store.completedNotesCount * 10 + store.waterGlasses * 4).toDouble(),
                          ],
                          lineColor: AppColors.purple,
                          height: 74,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Friends Squad Row OR Share the Vibe card when 0 friends yet!
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: store.friends.isEmpty
                      ? ShareTheVibeCard(
                          title: 'Belum Ada Teman',
                          subtitle: 'Bagikan username @${store.userHandle} biar temanmu daftar & bisa chat bareng!',
                          buttonLabel: '+ Undang Teman',
                          onPressed: () => onNavigateTab(3),
                        )
                      : Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.canvas,
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: AppColors.divider),
                            boxShadow: AppShadows.softCard,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Teman Aktif', style: AppText.h2(size: 15)),
                                  GestureDetector(
                                    onTap: () => onNavigateTab(3),
                                    child: Text('Lihat', style: AppText.label(size: 12, color: AppColors.purple)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: store.friends
                                      .map((f) => Padding(
                                            padding: const EdgeInsets.only(right: 14),
                                            child: Column(
                                              children: [
                                                FriendAvatar(
                                                  initials: f.initials,
                                                  color: f.avatarColor,
                                                  size: 48,
                                                  online: f.online,
                                                ),
                                                const SizedBox(height: 5),
                                                Text(
                                                  f.name.split(' ').first,
                                                  style: AppText.label(size: 11, color: AppColors.ink),
                                                ),
                                              ],
                                            ),
                                          ))
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),

              // Schedule section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('JADWAL HARI INI', style: AppText.display(size: 16)),
                      GestureDetector(
                        onTap: () => onNavigateTab(1),
                        child: Text('Semua', style: AppText.label(size: 12, color: AppColors.purple)),
                      ),
                    ],
                  ),
                ),
              ),

              if (scheduleItems.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 118),
                    child: PurpleActionButton(
                      label: 'Tambah jadwal pertamamu',
                      onTap: onOpenQuickAdd,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 118),
                  sliver: SliverList.separated(
                    itemCount: scheduleItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final item = scheduleItems[i];
                      final bg = i == 0
                          ? AppColors.amber
                          : i == 1
                              ? AppColors.purple
                              : AppColors.canvas;
                      final fg = i == 0
                          ? AppColors.ink
                          : i == 1
                              ? Colors.white
                              : AppColors.ink;
                      final sub = i == 0
                          ? AppColors.ink.withValues(alpha: 0.72)
                          : i == 1
                              ? Colors.white.withValues(alpha: 0.85)
                              : AppColors.inkMuted;
                      return SpringTap(
                        onTap: item.onTap,
                        child: ScheduleRowCard(
                          bgColor: bg,
                          textColor: fg,
                          subColor: sub,
                          title: item.title,
                          subtitle: item.subtitle,
                          trailing: item.trailing,
                          leadingIcon: item.icon,
                          checked: item.checked,
                          onTap: item.onTap,
                          onCheck: item.onCheck,
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRemindersSheet(BuildContext context, AppStore store) {
    final nextRun = store.nextRun;
    showMascotSheet(
      context: context,
      coach: store.activeCoachId,
      pose: MascotPose.think,
      title: 'PENGINGAT',
      subtitle: 'Biar jadwal hari ini makin rapi',
      child: Column(
        children: [
          if (store.friendRequests.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.purpleSoft, borderRadius: BorderRadius.circular(20)),
              child: Row(
                children: [
                  const Icon(Icons.person_add_rounded, color: AppColors.purple),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${store.friendRequests.length} permintaan pertemanan baru!',
                      style: AppText.body(size: 13, weight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          if (nextRun != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(backgroundColor: AppColors.lime, child: Icon(Icons.directions_run_rounded, color: AppColors.ink)),
              title: Text('${nextRun.title} (${nextRun.timeLabel})', style: AppText.body(weight: FontWeight.w800)),
              subtitle: Text('${nextRun.dayLabel} • ${nextRun.targetKm} km', style: AppText.label()),
            ),
          ...store.mealSchedule.where((s) => s.enabled).map((s) {
            final done = store.hasMealTypeToday(s.type);
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: done ? AppColors.mint : AppColors.amberSoft,
                child: Icon(done ? Icons.check_rounded : Icons.restaurant_rounded, color: AppColors.ink),
              ),
              title: Text('${s.type.label} • ${s.timeLabel}', style: AppText.body(weight: FontWeight.w800)),
              subtitle: Text(done ? 'Sudah selesai' : s.menuHint, style: AppText.label()),
            );
          }),
          const SizedBox(height: 12),
          BlackPillButton(label: 'Tutup', fullWidth: true, onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

void _showAddHabitDialog(BuildContext context, AppStore store) {
  final ctrl = TextEditingController();
  var iconKey = 'star';
  const icons = [
    ('sugar', 'Tanpa gula'),
    ('book', 'Baca'),
    ('walk', 'Jalan'),
    ('water', 'Air'),
    ('stretch', 'Stretch'),
    ('sleep', 'Tidur cepat'),
  ];
  showMascotSheet(
    context: context,
    coach: store.activeCoachId,
    pose: MascotPose.happy,
    title: 'KEBIASAAN BARU',
    subtitle: 'Centang tiap hari buat jaga streak!',
    child: StatefulBuilder(
      builder: (ctx, setModalState) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: 'Nama kebiasaan',
              hintText: 'Mis. Tanpa minuman manis',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: icons.map((pair) {
              return ChoiceChip(
                label: Text(pair.$2),
                selected: iconKey == pair.$1,
                selectedColor: Editorial.mint,
                onSelected: (_) => setModalState(() {
                  iconKey = pair.$1;
                  if (ctrl.text.trim().isEmpty) ctrl.text = pair.$2;
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          BlackPillButton(
            label: 'Tambah Kebiasaan',
            fullWidth: true,
            color: AppColors.purple,
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              store.addHabit(title: ctrl.text.trim(), iconKey: iconKey);
              Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    ),
  );
}

class _HabitPresetChip extends StatelessWidget {
  final String title;
  final String iconKey;
  final String colorHex;
  final AppStore store;

  const _HabitPresetChip(this.title, this.iconKey, this.colorHex, this.store);

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text('+ $title', style: AppText.label(size: 11, color: Editorial.ink)),
      backgroundColor: AppColors.pearl,
      shape: const StadiumBorder(side: BorderSide(color: AppColors.divider)),
      onPressed: () => store.addHabit(title: title, iconKey: iconKey, colorHex: colorHex),
    );
  }
}

class _QuickIconBtn extends StatelessWidget {
  final Color color;
  final Color iconColor;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickIconBtn({
    required this.color,
    required this.iconColor,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(height: 6),
          Text(label, style: AppText.label(size: 11.5, color: AppColors.ink, weight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _CheckInTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;
  final double progress;
  final Color barColor;
  final VoidCallback onTap;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _CheckInTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
    required this.progress,
    required this.barColor,
    required this.onTap,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.divider),
          boxShadow: AppShadows.softCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 17, color: iconColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label, style: AppText.label(size: 12, color: AppColors.inkMuted)),
                ),
                if (actionLabel != null && onAction != null)
                  SpringTap(
                    onTap: onAction,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        actionLabel!,
                        style: AppText.label(size: 10.5, weight: FontWeight.w800, color: iconColor),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(value, style: AppText.stat(size: 20)),
            const SizedBox(height: 2),
            Text(sub, style: AppText.label(size: 11, color: AppColors.inkLight)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress),
                duration: const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  backgroundColor: AppColors.softGray,
                  valueColor: AlwaysStoppedAnimation(barColor),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeScheduleEntry {
  final String title;
  final String subtitle;
  final String trailing;
  final IconData icon;
  final bool checked;
  final VoidCallback onTap;
  final VoidCallback onCheck;

  const _HomeScheduleEntry({
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.icon,
    required this.checked,
    required this.onTap,
    required this.onCheck,
  });
}
