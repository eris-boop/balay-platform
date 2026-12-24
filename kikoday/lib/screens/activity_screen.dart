import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/rust_core.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/macro_animations.dart';
import '../widgets/mascot_painter.dart';
import '../widgets/motion_art.dart';
import 'run_timer_screen.dart';

class ActivityScreen extends StatefulWidget {
  final int subTab;
  final ValueChanged<int> onSubTabChanged;

  const ActivityScreen({
    super.key,
    required this.subTab,
    required this.onSubTabChanged,
  });

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  final _searchCtrl = TextEditingController();
  String _noteFilter = 'all'; // all, pending, done, important

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header + peeking mascot corner (Video 1 "My words" vibe!)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.subTab == 0
                              ? 'CATATAN'
                              : widget.subTab == 1
                                  ? 'MAKAN'
                                  : 'JADWAL LARI',
                          style: AppText.display(size: 25),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.subTab == 0
                              ? 'Rencana & hal yang mau dilakukan hari ini'
                              : widget.subTab == 1
                                  ? 'Jadwal makan & sudah makan berapa kali'
                                  : 'Atur kapan lari & mulai timer langsung',
                          style: AppText.label(size: 12, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  AnimatedMascot(
                    coach: store.activeCoachId,
                    pose: widget.subTab == 1
                        ? MascotPose.eat
                        : widget.subTab == 2
                            ? MascotPose.run
                            : MascotPose.wave,
                    size: 62,
                    showLegs: false,
                  ),
                ],
              ),
            ),

            // Segmented pill toggle (Video 2!)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: PillSegmentedToggle(
                labels: const ['Catatan', 'Makan', 'Lari'],
                icons: const [
                  Icons.sticky_note_2_rounded,
                  Icons.restaurant_rounded,
                  Icons.directions_run_rounded,
                ],
                selectedIndex: widget.subTab,
                onChanged: widget.onSubTabChanged,
                activeColor: widget.subTab == 1
                    ? AppColors.mintDeep
                    : widget.subTab == 2
                        ? AppColors.ink
                        : AppColors.purple,
              ),
            ),

            // Sub-tab content
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 120),
                child: widget.subTab == 0
                    ? _buildNotesTab(context, store)
                    : widget.subTab == 1
                        ? _buildMealsTab(context, store)
                        : _buildRunsTab(context, store),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- TAB 0: CATATAN ----------------
  Widget _buildNotesTab(BuildContext context, AppStore store) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = store.notes.where((n) {
      if (_noteFilter == 'pending' && n.done) return false;
      if (_noteFilter == 'done' && !n.done) return false;
      if (_noteFilter == 'important' && !n.important) return false;
      if (q.isNotEmpty &&
          !n.title.toLowerCase().contains(q) &&
          !n.detail.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    final progress =
        store.notes.isEmpty ? 0.0 : store.completedNotesCount / store.notes.length;

    return ListView(
      key: const ValueKey('notes_tab'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 118),
      physics: const BouncingScrollPhysics(),
      children: [
        // Progress pill card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.sky,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Progres hari ini', style: AppText.body(size: 13, weight: FontWeight.w800)),
                  StatPill(
                    text: '${store.completedNotesCount}/${store.notes.length} selesai',
                    bg: Colors.white,
                    fg: AppColors.skyDeep,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 9,
                  backgroundColor: Colors.white.withValues(alpha: 0.65),
                  valueColor: const AlwaysStoppedAnimation(AppColors.ink),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Search input (Video 1 "My words" search bar!)
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Cari catatan hari ini...',
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.inkMuted),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),

        // Filter chips (Video 1 exact pill filter style!)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'Semua (${store.notes.length})',
                active: _noteFilter == 'all',
                onTap: () => setState(() => _noteFilter = 'all'),
              ),
              _FilterChip(
                label: 'Belum (${store.pendingNotesCount})',
                active: _noteFilter == 'pending',
                onTap: () => setState(() => _noteFilter = 'pending'),
              ),
              _FilterChip(
                label: 'Selesai (${store.completedNotesCount})',
                active: _noteFilter == 'done',
                onTap: () => setState(() => _noteFilter = 'done'),
              ),
              _FilterChip(
                label: 'Penting (${store.notes.where((n) => n.important).length})',
                active: _noteFilter == 'important',
                onTap: () => setState(() => _noteFilter = 'important'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        PurpleActionButton(
          label: 'Tambah catatan baru',
          onTap: () => showAddNoteSheet(context, store),
        ),
        const SizedBox(height: 12),

        if (filtered.isEmpty)
          _EmptyCard(
            coach: store.activeCoachId,
            title: 'Belum ada catatan di sini',
            subtitle: 'Tambahkan rencana hari ini atau tag @${store.activeCoach.handle} di chat!',
          )
        else
          ...filtered.map((note) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: AppShadows.softCard,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () => store.toggleNote(note.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 28,
                          height: 28,
                          margin: const EdgeInsets.only(top: 2),
                          decoration: BoxDecoration(
                            color: note.done ? AppColors.purple : AppColors.softGray,
                            borderRadius: BorderRadius.circular(9),
                            border: note.done
                                ? null
                                : Border.all(color: AppColors.divider, width: 1.5),
                          ),
                          child: note.done
                              ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => store.toggleNote(note.id),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      note.title,
                                      style: AppText.body(
                                        size: 15,
                                        weight: FontWeight.w800,
                                        color: note.done ? AppColors.inkLight : AppColors.ink,
                                      ).copyWith(
                                        decoration: note.done ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                  ),
                                  if (note.important)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 4),
                                      child: Icon(Icons.star_rounded, size: 18, color: AppColors.amber),
                                    ),
                                ],
                              ),
                              if (note.detail.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  note.detail,
                                  style: AppText.body(size: 12, color: AppColors.inkMuted),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  StatPill(
                                    text: note.category.label,
                                    bg: note.category.color,
                                    fg: AppColors.ink,
                                  ),
                                  if (note.timeLabel.isNotEmpty)
                                    StatPill(
                                      text: note.timeLabel,
                                      icon: Icons.schedule_rounded,
                                      bg: AppColors.softGray,
                                      fg: AppColors.inkMuted,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => showAddNoteSheet(context, store, existing: note),
                        icon: const Icon(Icons.edit_outlined, size: 19, color: AppColors.purple),
                      ),
                      IconButton(
                        onPressed: () => store.deleteNote(note.id),
                        icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.inkLight),
                      ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

  // ---------------- TAB 1: MAKAN ----------------
  Widget _buildMealsTab(BuildContext context, AppStore store) {
    final meals = store.todayMeals;

    return ListView(
      key: const ValueKey('meals_tab'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 118),
      physics: const BouncingScrollPhysics(),
      children: [
        // Hero Macro Donut Card (Kalori / Karbo / Protein / Lemak + Animated Donut!)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.canvas,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppColors.divider),
            boxShadow: AppShadows.softCard,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  AnimatedMacroDonut(
                    calories: store.todayCalories,
                    carbsG: store.todayCarbs == 0 ? 1 : store.todayCarbs,
                    proteinG: store.todayProtein == 0 ? 1 : store.todayProtein,
                    fatG: store.todayFat == 0 ? 1 : store.todayFat,
                    size: 118,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${meals.length} / ${store.mealTarget} KALI MAKAN',
                          style: AppText.display(size: 15),
                        ),
                        const SizedBox(height: 10),
                        AnimatedMacroBar(label: 'Karbohidrat', grams: store.todayCarbs, target: 250, color: Editorial.amber),
                        const SizedBox(height: 7),
                        AnimatedMacroBar(label: 'Protein', grams: store.todayProtein, target: 75, color: Editorial.mint),
                        const SizedBox(height: 7),
                        AnimatedMacroBar(label: 'Lemak', grams: store.todayFat, target: 65, color: Editorial.orchid),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatPill(
                      text: 'Serat ${store.todayFiber}g',
                      icon: Icons.eco_rounded,
                      bg: AppColors.mintSoft,
                      fg: AppColors.mintDeep,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatPill(
                      text: 'Natrium ${store.todaySodium}mg',
                      icon: Icons.water_damage_outlined,
                      bg: store.todaySodium > 2000 ? AppColors.pinkSoft : AppColors.skySoft,
                      fg: store.todaySodium > 2000 ? AppColors.danger : AppColors.skyDeep,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // WHO Sugar Meter Card (Gula Harian + quick 1-tap drink buttons!)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.canvas,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: store.todaySugar > store.sugarTarget
                  ? AppColors.danger.withValues(alpha: 0.45)
                  : AppColors.divider,
            ),
            boxShadow: AppShadows.softCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnimatedSugarGauge(
                    sugarG: store.todaySugar,
                    targetG: store.sugarTarget,
                    size: 112,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('PELACAK GULA', style: AppText.display(size: 14))),
                            PulseBadge(
                              text: store.todaySugar > store.sugarTarget
                                  ? 'Berlebih!'
                                  : store.todaySugar >= (store.sugarTarget * 0.72)
                                      ? 'Waspada'
                                      : 'Aman',
                              bg: store.todaySugar > store.sugarTarget
                                  ? const Color(0xFFFFE5E5)
                                  : store.todaySugar >= (store.sugarTarget * 0.72)
                                      ? AppColors.amberSoft
                                      : AppColors.mintSoft,
                              fg: store.todaySugar > store.sugarTarget
                                  ? AppColors.danger
                                  : store.todaySugar >= (store.sugarTarget * 0.72)
                                      ? AppColors.amberDeep
                                      : AppColors.mintDeep,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${store.todaySugar}g / ${store.sugarTarget}g batas harian (~${store.todaySugarTeaspoons.toStringAsFixed(1)} sendok teh)',
                          style: AppText.body(size: 12, color: AppColors.inkMuted),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          store.todaySugar > store.sugarTarget
                              ? 'Kurangi minuman manis & perbanyak air putih hari ini!'
                              : 'Batas aman WHO: maks ${store.sugarTarget}g gula tambahan/hari.',
                          style: AppText.label(
                            size: 10.5,
                            color: store.todaySugar > store.sugarTarget ? AppColors.danger : AppColors.inkLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _QuickSugarChip('Es teh manis +18g', () {
                      store.logMeal(
                        type: MealType.camilan,
                        name: 'Es teh manis',
                        calories: 95,
                        carbsG: 22,
                        sugarG: 18,
                        sodiumMg: 15,
                        healthScore: 4,
                        glycemicLevel: 'tinggi',
                        aiTip: 'Ganti jadi es teh tawar hemat ~18g gula!',
                      );
                    }),
                    const SizedBox(width: 6),
                    _QuickSugarChip('Kopi susu +14g', () {
                      store.logMeal(
                        type: MealType.camilan,
                        name: 'Kopi susu gula aren',
                        calories: 165,
                        carbsG: 21,
                        sugarG: 14,
                        fatG: 5,
                        healthScore: 5,
                        glycemicLevel: 'sedang',
                        aiTip: 'Minta less sugar biar tetap nikmat & ringan.',
                      );
                    }),
                    const SizedBox(width: 6),
                    _QuickSugarChip('Boba +32g', () {
                      store.logMeal(
                        type: MealType.camilan,
                        name: 'Minuman boba',
                        calories: 320,
                        carbsG: 54,
                        sugarG: 32,
                        fatG: 7,
                        healthScore: 3,
                        glycemicLevel: 'tinggi',
                        aiTip: 'Gula tinggi! Imbangi air putih & jalan kaki 15 mnt.',
                      );
                    }),
                    const SizedBox(width: 6),
                    _QuickSugarChip('Buah segar +6g', () {
                      store.logMeal(
                        type: MealType.camilan,
                        name: 'Buah segar potong',
                        calories: 80,
                        carbsG: 18,
                        sugarG: 6,
                        fiberG: 4,
                        healthScore: 9,
                        glycemicLevel: 'rendah',
                        aiTip: 'Mantap! Gula alami + serat tinggi.',
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // AI Nutrition Analyzer CTA Card (swirling AiRibbonOrb!)
        GestureDetector(
          onTap: () => showLogMealSheet(context, store),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Editorial.ink,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                const AiRibbonOrb(size: 50, active: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Hitung Kalori & Karbo', style: AppText.h2(size: 15, color: Colors.white)),
                      Text(
                        'Ketik makanan A–Z, biar dihitung otomatis!',
                        style: AppText.label(size: 11.5, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Editorial.amber, borderRadius: BorderRadius.circular(999)),
                  child: Text('Hitung', style: AppText.label(size: 11.5, weight: FontWeight.w800, color: Editorial.ink)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Quick 1-tap meal log grid
        Text('Catat makan cepat', style: AppText.h2(size: 15)),
        const SizedBox(height: 8),
        Row(
          children: MealType.values.map((t) {
            final done = store.hasMealTypeToday(t);
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: t == MealType.malam ? 0 : 8),
                child: GestureDetector(
                  onTap: () => showLogMealSheet(context, store, presetType: t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                    decoration: BoxDecoration(
                      color: done ? AppColors.ink : AppColors.canvas,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: AppShadows.softCard,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          done ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                          size: 20,
                          color: done ? AppColors.mint : AppColors.purple,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          t.shortLabel,
                          style: AppText.label(
                            size: 11,
                            weight: FontWeight.w800,
                            color: done ? Colors.white : AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),

        // Water cups tracker with live sloshing wave tank!
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.canvas,
            borderRadius: BorderRadius.circular(24),
            boxShadow: AppShadows.softCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnimatedWaterTank(
                    fillRatio: store.waterTarget <= 0
                        ? 0
                        : (store.waterGlasses / store.waterTarget).clamp(0.0, 1.0),
                    label: '${store.waterGlasses}/${store.waterTarget}',
                    size: 64,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Air putih hari ini', style: AppText.h2(size: 15)),
                        const SizedBox(height: 2),
                        Text(
                          '${store.waterGlasses * 250} ml dari ${store.waterTarget * 250} ml',
                          style: AppText.label(
                            size: 11.5,
                            weight: FontWeight.w700,
                            color: AppColors.skyDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SpringTap(
                    onTap: () => store.changeWater(-1),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: AppColors.softGray,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.remove_rounded, size: 17, color: AppColors.ink),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SpringTap(
                    onTap: () => store.changeWater(1),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: AppColors.skyDeep,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add_rounded, size: 17, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: List.generate(store.waterTarget, (i) {
                  final filled = i < store.waterGlasses;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i == store.waterTarget - 1 ? 0 : 6),
                      child: SpringTap(
                        onTap: () => store.changeWater(filled ? -1 : 1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutBack,
                          height: 38,
                          decoration: BoxDecoration(
                            color: filled ? AppColors.sky : AppColors.softGray,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Icons.water_drop_rounded,
                            size: 18,
                            color: filled ? AppColors.skyDeep : AppColors.inkLight,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Meal Schedule (Video 2 stacked rows!)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('JADWAL MAKAN', style: AppText.display(size: 16)),
            Text('Tap untuk catat', style: AppText.label(size: 11, color: AppColors.inkMuted)),
          ],
        ),
        const SizedBox(height: 8),
        ...store.mealSchedule.asMap().entries.map((entry) {
          final i = entry.key;
          final slot = entry.value;
          final done = store.hasMealTypeToday(slot.type);
          final bg = done
              ? AppColors.softGray
              : i == 0
                  ? AppColors.amber
                  : i == 1
                      ? AppColors.purple
                      : AppColors.canvas;
          final fg = (!done && i == 1) ? Colors.white : AppColors.ink;
          final sub = (!done && i == 1)
              ? Colors.white.withValues(alpha: 0.85)
              : AppColors.inkMuted;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ScheduleRowCard(
              bgColor: bg,
              textColor: fg,
              subColor: sub,
              title: slot.type.label,
              subtitle: slot.menuHint,
              trailing: done ? 'Selesai' : slot.timeLabel,
              leadingIcon: Icons.restaurant_rounded,
              checked: done,
              onTap: () => _showEditSlotSheet(context, store, slot),
              onCheck: () => showLogMealSheet(context, store, presetType: slot.type),
            ),
          );
        }),

        const SizedBox(height: 14),
        Text('RIWAYAT HARI INI', style: AppText.display(size: 16)),
        const SizedBox(height: 8),
        if (meals.isEmpty)
          _EmptyCard(
            coach: store.activeCoachId,
            title: 'Belum ada makan tercatat',
            subtitle: 'Tap salah satu tombol di atas atau bilang ke @${store.activeCoach.handle}!',
          )
        else
          ...meals.map((m) => Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.mint.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.lunch_dining_rounded, size: 20, color: AppColors.mintDeep),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.name, style: AppText.body(size: 14, weight: FontWeight.w800)),
                          Text(
                            '${m.type.label} • ${formatHm(m.loggedAt)} • ~${m.calories} kkal',
                            style: AppText.label(size: 11, color: AppColors.inkMuted),
                          ),
                          if (m.carbsG > 0 || m.sugarG > 0 || m.proteinG > 0 || m.fatG > 0) ...[
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 5,
                              runSpacing: 4,
                              children: [
                                StatPill(text: 'Karbo ${m.carbsG}g', bg: AppColors.amberSoft, fg: AppColors.amberDeep),
                                if (m.sugarG > 0)
                                  StatPill(
                                    text: 'Gula ${m.sugarG}g',
                                    bg: m.sugarG >= 16 ? const Color(0xFFFFE5E5) : AppColors.skySoft,
                                    fg: m.sugarG >= 16 ? AppColors.danger : AppColors.skyDeep,
                                  ),
                                StatPill(text: 'Prot ${m.proteinG}g', bg: AppColors.mintSoft, fg: AppColors.mintDeep),
                                StatPill(text: 'Lemak ${m.fatG}g', bg: AppColors.pinkSoft, fg: AppColors.pinkDeep),
                                if (m.fiberG > 0)
                                  StatPill(text: 'Serat ${m.fiberG}g', bg: AppColors.mintSoft, fg: AppColors.mintDeep),
                                if (m.sodiumMg > 0)
                                  StatPill(text: 'Na ${m.sodiumMg}mg', bg: AppColors.softGray, fg: AppColors.inkMuted),
                              ],
                            ),
                          ],
                          if (m.aiTip.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(m.aiTip, style: AppText.label(size: 10.5, color: AppColors.purple)),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => store.deleteMealLog(m.id),
                      icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.inkLight),
                    ),
                  ],
                ),
              )),
      ],
    );
  }

  // ---------------- TAB 2: LARI ----------------
  Widget _buildRunsTab(BuildContext context, AppStore store) {
    final nextRun = store.nextRun;
    final completedCount = store.runs.where((r) => r.completed).length;

    return ListView(
      key: const ValueKey('runs_tab'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 118),
      physics: const BouncingScrollPhysics(),
      children: [
        // Video 2 Hero Run Card (center mascot + bold uppercase title + black pill Start!)
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          decoration: BoxDecoration(
            color: AppColors.canvas,
            borderRadius: BorderRadius.circular(30),
            boxShadow: AppShadows.softCard,
          ),
          child: Column(
            children: [
              AnimatedMascot(
                coach: store.activeCoachId,
                pose: MascotPose.run,
                size: 142,
                showShadow: true,
              ),
              const SizedBox(height: 8),
              Text(
                (nextRun?.title ?? 'SIAP LARI BARENG').toUpperCase(),
                textAlign: TextAlign.center,
                style: AppText.display(size: 21),
              ),
              const SizedBox(height: 4),
              Text(
                nextRun != null
                    ? '${nextRun.dayLabel} • ${nextRun.timeLabel} • ${nextRun.targetKm} km • ${nextRun.location}'
                    : 'Total selesai ${store.totalRunKmCompleted.toStringAsFixed(1)} km ($completedCount sesi)',
                textAlign: TextAlign.center,
                style: AppText.body(size: 13, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  BlackPillButton(
                    label: nextRun != null ? 'Mulai Timer' : 'Buat Jadwal',
                    icon: Icons.play_arrow_rounded,
                    onPressed: () {
                      if (nextRun != null) {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => RunTimerScreen(run: nextRun)),
                        );
                      } else {
                        showAddRunSheet(context, store);
                      }
                    },
                  ),
                  if (nextRun != null) ...[
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      onPressed: () async {
                        final msg =
                            'Yuk lari bareng! 🏃\n${nextRun.title}\n📅 ${nextRun.dayLabel}, jam ${nextRun.timeLabel}\n📍 ${nextRun.location} (${nextRun.targetKm} km)';
                        final ok = await store.openWhatsApp(message: msg);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('WhatsApp tidak tersedia di perangkat ini.')),
                          );
                        }
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.waGreen.withValues(alpha: 0.16),
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.share_rounded, color: Color(0xFF15803D)),
                      tooltip: 'Ajak via WhatsApp',
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        PurpleActionButton(
          label: 'Tambah jadwal lari',
          icon: Icons.directions_run_rounded,
          onTap: () => showAddRunSheet(context, store),
        ),
        const SizedBox(height: 16),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('RENCANA LARI', style: AppText.display(size: 16)),
            Text(
              '${store.totalRunKmCompleted.toStringAsFixed(1)} km selesai',
              style: AppText.label(size: 12, weight: FontWeight.w800, color: AppColors.purple),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Exact Video 2 Day 1 amber -> Day 2 purple -> soft gray stacked rows!
        ...store.runs.asMap().entries.map((entry) {
          final i = entry.key;
          final r = entry.value;
          final bg = r.completed
              ? AppColors.softGray
              : i == 0
                  ? AppColors.amber
                  : i == 1
                      ? AppColors.purple
                      : AppColors.canvas;
          final fg = (!r.completed && i == 1) ? Colors.white : AppColors.ink;
          final sub = (!r.completed && i == 1)
              ? Colors.white.withValues(alpha: 0.85)
              : AppColors.inkMuted;
          final friendsLabel = r.friendIds.isEmpty
              ? 'Solo'
              : '+${r.friendIds.length} temen';
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ScheduleRowCard(
              bgColor: bg,
              textColor: fg,
              subColor: sub,
              title: '${r.dayLabel} • ${r.title}',
              subtitle: '${r.targetKm} km • ${r.targetMinutes} mnt • $friendsLabel',
              trailing: r.completed ? 'Selesai' : r.timeLabel,
              leadingIcon: Icons.directions_run_rounded,
              checked: r.completed,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => RunTimerScreen(run: r)),
              ),
              onCheck: () => store.toggleRunCompleted(r.id),
            ),
          );
        }),
      ],
    );
  }

  void _showEditSlotSheet(BuildContext context, AppStore store, MealScheduleSlot slot) {
    final timeCtrl = TextEditingController(text: slot.timeLabel);
    final menuCtrl = TextEditingController(text: slot.menuHint);
    showMascotSheet(
      context: context,
      coach: store.activeCoachId,
      pose: MascotPose.eat,
      title: 'ATUR ${slot.type.label.toUpperCase()}',
      subtitle: 'Sesuaikan jam makan & menu favoritmu',
      child: Column(
        children: [
          TextField(
            controller: timeCtrl,
            decoration: const InputDecoration(
              labelText: 'Jam makan (mis. 12:30)',
              prefixIcon: Icon(Icons.schedule_rounded),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: menuCtrl,
            decoration: const InputDecoration(
              labelText: 'Ide menu',
              prefixIcon: Icon(Icons.restaurant_menu_rounded),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    showLogMealSheet(context, store, presetType: slot.type);
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Catat Makan'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BlackPillButton(
                  label: 'Simpan',
                  fullWidth: true,
                  color: AppColors.purple,
                  onPressed: () {
                    store.updateMealSlot(
                      slot.id,
                      timeLabel: timeCtrl.text.trim(),
                      menuHint: menuCtrl.text.trim(),
                    );
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: active ? AppColors.purple : AppColors.canvas,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? AppColors.purple : AppColors.divider),
          ),
          child: Text(
            label,
            style: AppText.label(
              size: 12,
              weight: FontWeight.w800,
              color: active ? Colors.white : AppColors.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final CoachId coach;
  final String title;
  final String subtitle;

  const _EmptyCard({
    required this.coach,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        children: [
          AnimatedMascot(coach: coach, pose: MascotPose.think, size: 96, showLegs: false),
          const SizedBox(height: 8),
          Text(title, style: AppText.h2(size: 16)),
          const SizedBox(height: 4),
          Text(subtitle, textAlign: TextAlign.center, style: AppText.body(size: 13, color: AppColors.inkMuted)),
        ],
      ),
    );
  }
}

// ==================== SHARED MODAL FORM HELPERS ====================

void showAddNoteSheet(BuildContext context, AppStore store, {NoteItem? existing}) {
  final titleCtrl = TextEditingController(text: existing?.title ?? '');
  final detailCtrl = TextEditingController(text: existing?.detail ?? '');
  final timeCtrl = TextEditingController(text: existing?.timeLabel.isNotEmpty == true ? existing!.timeLabel : '16:00');
  var cat = existing?.category ?? NoteCategory.harian;
  var important = existing?.important ?? false;

  const suggestions = ['Minum vitamin', 'Baca buku', 'Beli buah', 'Kerjain tugas', 'Stretching 10 mnt'];

  showMascotSheet(
    context: context,
    coach: store.activeCoachId,
    pose: MascotPose.peek,
    title: existing == null ? 'CATATAN BARU' : 'UBAH CATATAN',
    subtitle: 'Atur aktivitas yang mau kamu kerjakan hari ini',
    child: StatefulBuilder(
      builder: (ctx, setModalState) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: titleCtrl,
            autofocus: false,
            decoration: const InputDecoration(
              labelText: 'Judul catatan',
              hintText: 'Mis. Beli pisang & air mineral',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: suggestions
                .map((s) => ActionChip(
                      label: Text(s, style: AppText.label(size: 11, color: AppColors.ink)),
                      backgroundColor: AppColors.canvas,
                      shape: const StadiumBorder(side: BorderSide(color: AppColors.divider)),
                      onPressed: () => titleCtrl.text = s,
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: detailCtrl,
            decoration: const InputDecoration(
              labelText: 'Detail (opsional)',
              hintText: 'Tambahkan catatan singkat...',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: timeCtrl,
            decoration: const InputDecoration(
              labelText: 'Jam pengingat',
              prefixIcon: Icon(Icons.schedule_rounded),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: NoteCategory.values
                .map((c) => ChoiceChip(
                      label: Text(c.label),
                      selected: cat == c,
                      selectedColor: c.color,
                      onSelected: (_) => setModalState(() => cat = c),
                    ))
                .toList(),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Tandai penting', style: AppText.body(weight: FontWeight.w700)),
            value: important,
            activeColor: AppColors.amber,
            onChanged: (v) => setModalState(() => important = v ?? false),
          ),
          const SizedBox(height: 6),
          BlackPillButton(
            label: existing == null ? 'Simpan Catatan' : 'Simpan Perubahan',
            fullWidth: true,
            color: AppColors.purple,
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty) return;
              if (existing == null) {
                store.addNote(
                  title: titleCtrl.text,
                  detail: detailCtrl.text,
                  timeLabel: timeCtrl.text,
                  category: cat,
                  important: important,
                );
              } else {
                store.updateNote(
                  id: existing.id,
                  title: titleCtrl.text,
                  detail: detailCtrl.text,
                  timeLabel: timeCtrl.text,
                  category: cat,
                  important: important,
                );
              }
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(existing == null ? 'Catatan tersimpan! (+10 XP)' : 'Catatan diperbarui!')),
              );
            },
          ),
        ],
      ),
    ),
  );
}

void showLogMealSheet(BuildContext context, AppStore store, {MealType presetType = MealType.siang}) {
  final foodCtrl = TextEditingController();
  var type = presetType;
  var analyzing = false;
  String? errorMsg;
  Map<String, dynamic>? result;
  QuickNutrition? instantPreview;

  const quickFoods = [
    'Nasi goreng telur + es teh manis',
    'Ayam bakar + nasi merah + sayur',
    'Oatmeal pisang & kopi susu',
    'Bakso urat + tahu',
    'Roti gandum & alpukat',
  ];

  showMascotSheet(
    context: context,
    coach: store.activeCoachId,
    pose: MascotPose.eat,
    title: 'HITUNG & CATAT MAKAN',
    subtitle: 'Tulis semua yang kamu makan (A–Z) biar kalori & karbo otomatis dihitung!',
    child: StatefulBuilder(
      builder: (ctx, setModalState) {
        Future<void> runAnalyze() async {
          final txt = foodCtrl.text.trim();
          if (txt.isEmpty) {
            setModalState(() => errorMsg = 'Tulis dulu makanan yang kamu makan ya.');
            return;
          }
          setModalState(() {
            analyzing = true;
            errorMsg = null;
          });
          try {
            final res = await store.analyzeMealNutrition(txt);
            final nut = res['nutrition'] as Map<String, dynamic>?;
            if (nut != null) {
              setModalState(() {
                result = nut;
                final mt = nut['type']?.toString() ?? '';
                type = MealType.values.firstWhere((e) => e.name == mt, orElse: () => type);
              });
              store.sparkles.burst();
            }
          } catch (e) {
            setModalState(() => errorMsg = e.toString());
          }
          setModalState(() => analyzing = false);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: MealType.values
                  .map((t) => ChoiceChip(
                        label: Text(t.label),
                        selected: type == t,
                        selectedColor: Editorial.mint,
                        onSelected: (_) => setModalState(() => type = t),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: foodCtrl,
              maxLines: 2,
              minLines: 1,
              onChanged: (txt) {
                final trimmed = txt.trim();
                setModalState(() {
                  instantPreview = trimmed.length >= 3
                      ? RustCore.analyzeNutrition(trimmed, sugarTarget: store.sugarTarget)
                      : null;
                });
              },
              decoration: const InputDecoration(
                fillColor: AppColors.canvas,
                labelText: 'Makan & minum apa?',
                hintText: 'Mis. Nasi padang rendang, telur balado, es teh manis',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: quickFoods
                  .map((f) => ActionChip(
                        label: Text(f, style: AppText.label(size: 10.5, color: Editorial.ink)),
                        backgroundColor: AppColors.canvas,
                        shape: const StadiumBorder(side: BorderSide(color: AppColors.divider)),
                        onPressed: () => setModalState(() {
                          foodCtrl.text = f;
                          instantPreview = RustCore.analyzeNutrition(f, sugarTarget: store.sugarTarget);
                        }),
                      ))
                  .toList(),
            ),
            if (instantPreview != null && result == null && !analyzing) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: instantPreview!.sugarG >= 18
                      ? const Color(0xFFFFF3F3)
                      : AppColors.mintSoft.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: instantPreview!.sugarG >= 18
                        ? AppColors.danger.withValues(alpha: 0.35)
                        : AppColors.mintDeep.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.bolt_rounded,
                          size: 15,
                          color: instantPreview!.sugarG >= 18 ? AppColors.danger : AppColors.mintDeep,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            instantPreview!.computedByRust
                                ? 'Estimasi Instan • Rust Native'
                                : 'Estimasi Instan',
                            style: AppText.label(
                              size: 10.5,
                              weight: FontWeight.w800,
                              color: instantPreview!.sugarG >= 18 ? AppColors.danger : AppColors.mintDeep,
                            ),
                          ),
                        ),
                        Text(
                          '~${instantPreview!.calories} kkal',
                          style: AppText.label(size: 11.5, weight: FontWeight.w900, color: Editorial.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        StatPill(text: 'Karbo ${instantPreview!.carbsG}g', bg: AppColors.amberSoft, fg: AppColors.amberDeep),
                        StatPill(
                          text: 'Gula ${instantPreview!.sugarG}g (~${instantPreview!.sugarTeaspoons} sdt)',
                          bg: instantPreview!.sugarG >= 18 ? const Color(0xFFFFE0E0) : AppColors.canvas,
                          fg: instantPreview!.sugarG >= 18 ? AppColors.danger : AppColors.mintDeep,
                        ),
                        StatPill(text: 'Prot ${instantPreview!.proteinG}g', bg: AppColors.canvas, fg: Editorial.ink),
                        StatPill(text: 'Glikemik ${instantPreview!.glycemicLevel}', bg: AppColors.purpleSoft, fg: AppColors.purple),
                      ],
                    ),
                    if (instantPreview!.sugarWarning.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        instantPreview!.sugarWarning,
                        style: AppText.label(size: 10.5, weight: FontWeight.w700, color: AppColors.danger),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (errorMsg != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(errorMsg!, style: AppText.label(size: 12, color: AppColors.danger)),
              ),
            if (analyzing)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: ShimmerScanBar(label: 'Menghitung kalori, karbo & protein...'),
              )
            else if (result == null)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: runAnalyze,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Editorial.ink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const StadiumBorder(),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18, color: Editorial.amber),
                  label: Text('Hitung Kalori & Karbo Otomatis', style: AppText.body(weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            if (result != null && !analyzing) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AnimatedMacroDonut(
                          calories: (result!['calories'] as num?)?.toInt() ?? 450,
                          carbsG: (result!['carbsG'] as num?)?.toInt() ?? 50,
                          proteinG: (result!['proteinG'] as num?)?.toInt() ?? 20,
                          fatG: (result!['fatG'] as num?)?.toInt() ?? 15,
                          size: 96,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${result!['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.h2(size: 14.5)),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 5,
                                runSpacing: 4,
                                children: [
                                  StatPill(text: 'Karbo ${result!['carbsG']}g', bg: AppColors.amberSoft, fg: AppColors.amberDeep),
                                  StatPill(
                                    text: 'Gula ${result!['sugarG'] ?? 0}g (~${(((result!['sugarG'] as num?)?.toDouble() ?? 0) / 4.2).toStringAsFixed(1)} sdt)',
                                    bg: ((result!['sugarG'] as num?)?.toInt() ?? 0) >= 16 ? const Color(0xFFFFE5E5) : AppColors.mintSoft,
                                    fg: ((result!['sugarG'] as num?)?.toInt() ?? 0) >= 16 ? AppColors.danger : AppColors.mintDeep,
                                  ),
                                  StatPill(text: 'Prot ${result!['proteinG']}g', bg: AppColors.mintSoft, fg: AppColors.mintDeep),
                                  StatPill(text: 'Lemak ${result!['fatG']}g', bg: AppColors.pinkSoft, fg: AppColors.pinkDeep),
                                  StatPill(text: 'Serat ${result!['fiberG'] ?? 0}g', bg: AppColors.skySoft, fg: AppColors.skyDeep),
                                  StatPill(text: 'Natrium ${result!['sodiumMg'] ?? 0}mg', bg: AppColors.softGray, fg: AppColors.inkMuted),
                                  StatPill(text: 'Glikemik ${result!['glycemicLevel'] ?? 'sedang'}', bg: AppColors.purpleSoft, fg: AppColors.purple),
                                  StatPill(text: 'Skor ${result!['healthScore']}/10', bg: AppColors.purpleSoft, fg: AppColors.purple),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if ((result!['sugarWarning'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFECEC),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.danger),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${result!['sugarWarning']}',
                                style: AppText.label(size: 11, weight: FontWeight.w700, color: AppColors.danger),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (result!['items'] is List && (result!['items'] as List).isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...((result!['items'] as List).take(5).map((it) {
                        if (it is! Map) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('• ${it['label'] ?? ''}', style: AppText.label(size: 11, color: Editorial.ink)),
                              ),
                              Text(
                                '${it['calories'] ?? 0} kkal • Gula ${it['sugar_g'] ?? 0}g',
                                style: AppText.label(size: 10.5, color: AppColors.inkMuted),
                              ),
                            ],
                          ),
                        );
                      })),
                    ],
                    if ((result!['tip'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('${result!['tip']}', style: AppText.label(size: 11.5, color: AppColors.inkMuted)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                if (result != null && !analyzing)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: runAnalyze,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Hitung Ulang'),
                    ),
                  ),
                if (result != null && !analyzing) const SizedBox(width: 10),
                Expanded(
                  child: BlackPillButton(
                    label: result != null
                        ? 'Simpan & Catat (+1)'
                        : (instantPreview != null ? 'Simpan Instan (+1)' : 'Catat Langsung'),
                    fullWidth: true,
                    color: AppColors.purple,
                    onPressed: () {
                      final r = result ?? instantPreview?.toApiMap();
                      store.logMeal(
                        type: type,
                        name: (r?['name'] ?? foodCtrl.text).toString().trim().isEmpty
                            ? type.label
                            : (r?['name'] ?? foodCtrl.text).toString().trim(),
                        calories: (r?['calories'] as num?)?.toInt() ?? type.defaultCalories,
                        carbsG: (r?['carbsG'] as num?)?.toInt() ?? 0,
                        sugarG: (r?['sugarG'] as num?)?.toInt() ?? 0,
                        proteinG: (r?['proteinG'] as num?)?.toInt() ?? 0,
                        fatG: (r?['fatG'] as num?)?.toInt() ?? 0,
                        fiberG: (r?['fiberG'] as num?)?.toInt() ?? 0,
                        sodiumMg: (r?['sodiumMg'] as num?)?.toInt() ?? 0,
                        healthScore: (r?['healthScore'] as num?)?.toInt() ?? 7,
                        glycemicLevel: (r?['glycemicLevel'] ?? 'sedang').toString(),
                        aiTip: (r?['tip'] ?? '').toString(),
                      );
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

void showAddRunSheet(BuildContext context, AppStore store) {
  final titleCtrl = TextEditingController(text: 'Lari Sore Santai');
  final timeCtrl = TextEditingController(text: '17:00');
  final locCtrl = TextEditingController(text: 'Taman Kota');
  var day = 'Hari ini';
  var km = 3.5;
  final selectedFriends = <String>{};

  showMascotSheet(
    context: context,
    coach: store.activeCoachId,
    pose: MascotPose.run,
    title: 'JADWAL LARI BARU',
    subtitle: 'Tentukan kapan lari & ajak temanmu!',
    child: StatefulBuilder(
      builder: (ctx, setModalState) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: titleCtrl,
            decoration: const InputDecoration(labelText: 'Nama sesi lari'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: ['Hari ini', 'Besok', 'Sabtu', 'Minggu']
                .map((d) => ChoiceChip(
                      label: Text(d),
                      selected: day == d,
                      selectedColor: AppColors.amber,
                      onSelected: (_) => setModalState(() => day = d),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: timeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Jam',
                    prefixIcon: Icon(Icons.schedule_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Lokasi',
                    prefixIcon: Icon(Icons.place_rounded),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Target jarak', style: AppText.body(weight: FontWeight.w700)),
              StatPill(text: '${km.toStringAsFixed(1)} km', bg: AppColors.lime),
            ],
          ),
          Slider(
            value: km,
            min: 1.0,
            max: 15.0,
            divisions: 28,
            activeColor: AppColors.purple,
            onChanged: (v) => setModalState(() => km = v),
          ),
          if (store.friends.isNotEmpty) ...[
            Text('Ajak teman', style: AppText.body(weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: store.friends.map((f) {
                final picked = selectedFriends.contains(f.id);
                return FilterChip(
                  label: Text(f.name.split(' ').first),
                  selected: picked,
                  selectedColor: AppColors.purpleSoft,
                  onSelected: (v) => setModalState(() {
                    if (v) {
                      selectedFriends.add(f.id);
                    } else {
                      selectedFriends.remove(f.id);
                    }
                  }),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 16),
          BlackPillButton(
            label: 'Simpan Jadwal Lari',
            fullWidth: true,
            color: AppColors.purple,
            onPressed: () {
              store.addRun(
                title: titleCtrl.text,
                dayLabel: day,
                timeLabel: timeCtrl.text.trim().isEmpty ? '17:00' : timeCtrl.text.trim(),
                targetKm: double.parse(km.toStringAsFixed(1)),
                targetMinutes: (km * 7.5).round().clamp(15, 120),
                location: locCtrl.text,
                friendIds: selectedFriends.toList(),
              );
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Jadwal lari ditambahkan! Semangat 🏃')),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class _QuickSugarChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickSugarChip(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.pearl,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add_circle_outline_rounded, size: 13.5, color: AppColors.purple),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppText.label(size: 11, weight: FontWeight.w800, color: Editorial.ink),
            ),
          ],
        ),
      ),
    );
  }
}
