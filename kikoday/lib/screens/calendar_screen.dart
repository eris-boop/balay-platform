import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/macro_animations.dart';
import '../widgets/motion_art.dart';

String fmtYmd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Google Calendar-style interactive Planner synced live to MySQL!
class CalendarScreen extends StatefulWidget {
  final VoidCallback? onOpenActivityNotes;

  const CalendarScreen({super.key, this.onOpenActivityNotes});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _selected = DateTime.now();
  DateTime _monthCursor = DateTime(DateTime.now().year, DateTime.now().month, 1);
  bool _monthExpanded = false;

  static const _months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];
  static const _days = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];

  String _humanDate(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tgt = DateTime(d.year, d.month, d.day);
    final diff = tgt.difference(today).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Besok';
    if (diff == -1) return 'Kemarin';
    return '${_days[d.weekday % 7]}, ${d.day} ${_months[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final ymd = fmtYmd(_selected);
    final dayEvents = store.eventsForDate(ymd);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_months[_monthCursor.month - 1]} ${_monthCursor.year}',
                            style: AppText.display(size: 22),
                          ),
                          Text(
                            'Atur agenda hari ini, besok & bulan depan',
                            style: AppText.label(size: 12, color: AppColors.inkMuted),
                          ),
                        ],
                      ),
                    ),
                    SpringTap(
                      onTap: () => setState(() => _monthExpanded = !_monthExpanded),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: _monthExpanded ? Editorial.ink : Editorial.periwinkleSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _monthExpanded ? Icons.view_week_rounded : Icons.calendar_month_rounded,
                              size: 16,
                              color: _monthExpanded ? Colors.white : Editorial.ink,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _monthExpanded ? 'Minggu' : 'Bulan',
                              style: AppText.label(
                                size: 11.5,
                                weight: FontWeight.w800,
                                color: _monthExpanded ? Colors.white : Editorial.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Quick jump pills (Hari ini / Besok / Lusa)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                child: Row(
                  children: [
                    _QuickDayChip(
                      label: 'Hari ini',
                      active: fmtYmd(_selected) == fmtYmd(DateTime.now()),
                      onTap: () {
                        final n = DateTime.now();
                        setState(() {
                          _selected = n;
                          _monthCursor = DateTime(n.year, n.month, 1);
                        });
                      },
                    ),
                    _QuickDayChip(
                      label: 'Besok',
                      active: fmtYmd(_selected) == fmtYmd(DateTime.now().add(const Duration(days: 1))),
                      onTap: () {
                        final n = DateTime.now().add(const Duration(days: 1));
                        setState(() {
                          _selected = n;
                          _monthCursor = DateTime(n.year, n.month, 1);
                        });
                      },
                    ),
                    _QuickDayChip(
                      label: 'Lusa',
                      active: fmtYmd(_selected) == fmtYmd(DateTime.now().add(const Duration(days: 2))),
                      onTap: () {
                        final n = DateTime.now().add(const Duration(days: 2));
                        setState(() {
                          _selected = n;
                          _monthCursor = DateTime(n.year, n.month, 1);
                        });
                      },
                    ),
                    const Spacer(),
                    if (widget.onOpenActivityNotes != null)
                      SpringTap(
                        onTap: widget.onOpenActivityNotes,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.softGray,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Makan & Lari',
                            style: AppText.label(size: 11, color: Editorial.ink),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Animated Week Capsule Strip (exact Image 2 oval pills!) OR full Month Grid!
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  child: _monthExpanded ? _buildMonthGrid(store) : _buildWeekCapsules(store),
                ),
              ),
            ),

            // Selected Day Header + Add Event Button
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_humanDate(_selected), style: AppText.display(size: 19)),
                          Text(
                            '${dayEvents.length} kegiatan terjadwal',
                            style: AppText.label(size: 11.5, color: AppColors.inkMuted),
                          ),
                        ],
                      ),
                    ),
                    SpringTap(
                      onTap: () => showEventEditorSheet(
                        context,
                        store,
                        initialDate: _selected,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: Editorial.ink,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.add_rounded, color: Colors.white, size: 18),
                            const SizedBox(width: 5),
                            Text('Agenda', style: AppText.label(size: 12, color: Colors.white, weight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Gantt-style mini Roadmap bars (exact Image 1 bottom-right!)
            if (dayEvents.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.pearl,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('TIMELINE', style: AppText.label(size: 10.5, weight: FontWeight.w800, color: Editorial.ink)),
                            Text('${dayEvents.where((e) => e.completed).length}/${dayEvents.length} selesai',
                                style: AppText.label(size: 10.5, color: AppColors.inkMuted)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ...dayEvents.take(4).toList().asMap().entries.map((entry) {
                          final i = entry.key;
                          final ev = entry.value;
                          final frac = (0.38 + (i % 3) * 0.16).clamp(0.32, 0.72);
                          final align = (i % 3) * 0.35;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: LayoutBuilder(
                              builder: (_, c) => Padding(
                                padding: EdgeInsets.only(left: c.maxWidth * align * 0.45),
                                child: Container(
                                  width: c.maxWidth * frac,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: ev.color,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${ev.startTime} • ${ev.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.label(
                                      size: 10.5,
                                      weight: FontWeight.w800,
                                      color: ev.color == Editorial.ink ? Colors.white : Editorial.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),

            // Event cards list (Google Calendar agenda cards with Edit & Delete!)
            if (dayEvents.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.pearl,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      children: [
                        const SpinningFlower3D(size: 84),
                        const SizedBox(height: 12),
                        Text('Belum ada agenda ${_humanDate(_selected).toLowerCase()}',
                            style: AppText.h2(size: 16), textAlign: TextAlign.center),
                        const SizedBox(height: 4),
                        Text(
                          'Set kegiatan besok misalnya baca buku 20 menit, lari sore, atau meeting penting!',
                          textAlign: TextAlign.center,
                          style: AppText.body(size: 12.5, color: AppColors.inkMuted),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            _PresetChip('Baca buku', '19:00', '#FFBE4F', () {
                              store.addEvent(
                                title: 'Baca buku 30 menit',
                                eventDate: ymd,
                                startTime: '19:00',
                                endTime: '19:30',
                                colorHex: '#FFBE4F',
                                category: 'belajar',
                              );
                            }),
                            _PresetChip('Lari sore', '17:00', '#97B2FF', () {
                              store.addEvent(
                                title: 'Lari sore santai',
                                eventDate: ymd,
                                startTime: '17:00',
                                endTime: '17:40',
                                location: 'Taman Kota',
                                colorHex: '#97B2FF',
                                category: 'olahraga',
                              );
                            }),
                            _PresetChip('Belajar bahasa', '20:00', '#EC93FF', () {
                              store.addEvent(
                                title: 'Latihan bahasa 15 menit',
                                eventDate: ymd,
                                startTime: '20:00',
                                endTime: '20:15',
                                colorHex: '#EC93FF',
                                category: 'belajar',
                              );
                            }),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                sliver: SliverList.separated(
                  itemCount: dayEvents.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final ev = dayEvents[i];
                    final isDone = ev.isCompletedOn(ymd);
                    final dark = ev.color == Editorial.ink;
                    final fg = dark ? Colors.white : Editorial.ink;
                    final sub = dark ? Colors.white70 : Editorial.ink.withValues(alpha: 0.72);
                    return StaggeredEntrance(
                      index: i,
                      child: SpringTap(
                        onTap: () => showEventEditorSheet(
                          context,
                          store,
                          initialDate: _selected,
                          existing: ev,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: ev.color,
                            borderRadius: BorderRadius.circular(26),
                          ),
                          child: Row(
                            children: [
                              BouncyCheck(
                                checked: isDone,
                                activeColor: dark ? Colors.white30 : Editorial.ink,
                                onTap: () => store.toggleEvent(ev.id, dateYmd: ymd),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            '${ev.startTime} - ${ev.endTime}${ev.location.isNotEmpty ? " • ${ev.location}" : ""}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppText.label(size: 11, color: sub, weight: FontWeight.w700),
                                          ),
                                        ),
                                        if (ev.isRecurring) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: dark ? 0.2 : 0.65),
                                              borderRadius: BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              ev.repeatLabel,
                                              style: AppText.label(size: 9.5, weight: FontWeight.w800, color: Editorial.ink),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      ev.title,
                                      style: AppText.h2(size: 16, color: fg).copyWith(
                                        decoration: isDone ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                    if (ev.notes.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(ev.notes, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body(size: 12, color: sub)),
                                    ],
                                  ],
                                ),
                              ),
                              if (i == 0 && !isDone)
                                const SwingBell3D(size: 46, badge: 1)
                              else
                                IconButton(
                                  onPressed: () => store.deleteEvent(ev.id),
                                  icon: Icon(Icons.delete_outline_rounded, color: sub, size: 20),
                                ),
                            ],
                          ),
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

  /// Exact Image 2 oval capsule week strip (`Sun 22 / Mon 23 / Tue 24` black active pill w/ star!)
  Widget _buildWeekCapsules(AppStore store) {
    final start = _selected.subtract(Duration(days: _selected.weekday % 7));
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (i) {
        final d = start.add(Duration(days: i));
        final active = fmtYmd(d) == fmtYmd(_selected);
        final count = store.eventCountForDate(fmtYmd(d));
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.5),
            child: SpringTap(
              onTap: () => setState(() => _selected = d),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: active ? Editorial.ink : AppColors.canvas,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: active ? Editorial.ink : AppColors.divider,
                    width: 1.2,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.star_rounded,
                      size: 12,
                      color: count > 0
                          ? (active ? Editorial.amber : Editorial.orange)
                          : (active ? Colors.white30 : Colors.transparent),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _days[i],
                      style: AppText.label(
                        size: 10,
                        color: active ? Colors.white70 : AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${d.day}',
                      style: AppText.body(
                        size: 14,
                        weight: FontWeight.w800,
                        color: active ? Colors.white : Editorial.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildMonthGrid(AppStore store) {
    final first = _monthCursor;
    final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
    final leadEmpty = first.weekday % 7;
    final totalCells = ((leadEmpty + daysInMonth + 6) ~/ 7) * 7;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pearl,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => setState(() => _monthCursor = DateTime(first.year, first.month - 1, 1)),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text('${_months[first.month - 1]} ${first.year}', style: AppText.h2(size: 15)),
              IconButton(
                onPressed: () => setState(() => _monthCursor = DateTime(first.year, first.month + 1, 1)),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          Row(
            children: _days
                .map((d) => Expanded(
                      child: Center(child: Text(d, style: AppText.label(size: 10.5, color: AppColors.inkMuted))),
                    ))
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, childAspectRatio: 1.05),
            itemBuilder: (_, idx) {
              final dayNum = idx - leadEmpty + 1;
              if (dayNum < 1 || dayNum > daysInMonth) return const SizedBox.shrink();
              final d = DateTime(first.year, first.month, dayNum);
              final active = fmtYmd(d) == fmtYmd(_selected);
              final cnt = store.eventCountForDate(fmtYmd(d));
              return GestureDetector(
                onTap: () => setState(() => _selected = d),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: active ? Editorial.ink : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '$dayNum',
                          style: AppText.label(
                            size: 12.5,
                            weight: active ? FontWeight.w800 : FontWeight.w600,
                            color: active ? Colors.white : Editorial.ink,
                          ),
                        ),
                      ),
                    ),
                    if (cnt > 0)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.only(top: 2),
                        decoration: const BoxDecoration(color: Editorial.orange, shape: BoxShape.circle),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickDayChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _QuickDayChip({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: SpringTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active ? Editorial.orange : AppColors.pearl,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: AppText.label(size: 11.5, color: active ? Colors.white : Editorial.ink, weight: FontWeight.w800),
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final String time;
  final String hex;
  final VoidCallback onTap;
  const _PresetChip(this.label, this.time, this.hex, this.onTap);

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.canvas,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.divider),
        ),
        child: Text('+ $label ($time)', style: AppText.label(size: 11.5, color: Editorial.ink)),
      ),
    );
  }
}

/// Google Calendar-style Add / Edit Event sheet with real DatePicker & TimePicker!
void showEventEditorSheet(
  BuildContext context,
  AppStore store, {
  required DateTime initialDate,
  CalendarEvent? existing,
}) {
  final titleCtrl = TextEditingController(text: existing?.title ?? '');
  final notesCtrl = TextEditingController(text: existing?.notes ?? '');
  final locCtrl = TextEditingController(text: existing?.location ?? '');
  var date = existing != null ? (DateTime.tryParse(existing.eventDate) ?? initialDate) : initialDate;
  var startTime = existing?.startTime ?? '09:00';
  var endTime = existing?.endTime ?? '10:00';
  var colorHex = existing?.colorHex ?? '#FFBE4F';
  final selectedRepeat = <int>{...(existing?.repeatDayList ?? const [])};

  const colorChoices = ['#FFBE4F', '#97B2FF', '#EC93FF', '#FF9234', '#63DCAB', '#111218'];
  const quickTitles = ['Baca buku 30 mnt', 'Lari sore', 'Belajar bahasa', 'Kerja fokus', 'Makan sehat'];
  const isoDayNames = [(1, 'Sen'), (2, 'Sel'), (3, 'Rab'), (4, 'Kam'), (5, 'Jum'), (6, 'Sab'), (7, 'Min')];

  showMascotSheet(
    context: context,
    coach: store.activeCoachId,
    pose: MascotPose.wave,
    title: existing == null ? 'AGENDA BARU' : 'UBAH AGENDA',
    subtitle: 'Tentukan tanggal, jam & detail kegiatanmu',
    child: StatefulBuilder(
      builder: (ctx, setModal) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: titleCtrl,
            decoration: const InputDecoration(
              fillColor: AppColors.canvas,
              labelText: 'Nama kegiatan',
              hintText: 'Mis. Baca buku Atomic Habits',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: quickTitles
                .map((s) => ActionChip(
                      label: Text(s, style: AppText.label(size: 11, color: Editorial.ink)),
                      backgroundColor: AppColors.canvas,
                      shape: const StadiumBorder(side: BorderSide(color: AppColors.divider)),
                      onPressed: () => titleCtrl.text = s,
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          // Real Date Picker button
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2025),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) setModal(() => date = picked);
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.canvas,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text(fmtYmd(date), style: AppText.label(size: 12, color: Editorial.ink)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Real Time Pickers
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(context: ctx, initialTime: const TimeOfDay(hour: 9, minute: 0));
                    if (t != null) {
                      setModal(() => startTime = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.canvas,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text('Mulai $startTime', style: AppText.label(size: 12, color: Editorial.ink)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(context: ctx, initialTime: const TimeOfDay(hour: 10, minute: 0));
                    if (t != null) {
                      setModal(() => endTime = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.canvas,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.stop_rounded, size: 18),
                  label: Text('Selesai $endTime', style: AppText.label(size: 12, color: Editorial.ink)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Recurring day rules (Sekali / Sen–Min / Sen–Jum / Sab–Min / Pilih hari sendiri!)
          Text('Ulangi jadwal', style: AppText.label(size: 12, weight: FontWeight.w800, color: Editorial.ink)),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Sekali'),
                selected: selectedRepeat.isEmpty,
                selectedColor: Editorial.ink,
                labelStyle: TextStyle(color: selectedRepeat.isEmpty ? Colors.white : Editorial.ink, fontSize: 11, fontWeight: FontWeight.w700),
                onSelected: (_) => setModal(() => selectedRepeat.clear()),
              ),
              ChoiceChip(
                label: const Text('Setiap hari (Sen–Min)'),
                selected: selectedRepeat.length == 7,
                selectedColor: Editorial.ink,
                labelStyle: TextStyle(color: selectedRepeat.length == 7 ? Colors.white : Editorial.ink, fontSize: 11, fontWeight: FontWeight.w700),
                onSelected: (_) => setModal(() => selectedRepeat
                  ..clear()
                  ..addAll([1, 2, 3, 4, 5, 6, 7])),
              ),
              ChoiceChip(
                label: const Text('Sen–Jum'),
                selected: selectedRepeat.length == 5 && !selectedRepeat.contains(6) && !selectedRepeat.contains(7),
                selectedColor: Editorial.ink,
                labelStyle: TextStyle(
                  color: (selectedRepeat.length == 5 && !selectedRepeat.contains(6) && !selectedRepeat.contains(7)) ? Colors.white : Editorial.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) => setModal(() => selectedRepeat
                  ..clear()
                  ..addAll([1, 2, 3, 4, 5])),
              ),
              ChoiceChip(
                label: const Text('Sab–Min'),
                selected: selectedRepeat.length == 2 && selectedRepeat.contains(6) && selectedRepeat.contains(7),
                selectedColor: Editorial.ink,
                labelStyle: TextStyle(
                  color: (selectedRepeat.length == 2 && selectedRepeat.contains(6) && selectedRepeat.contains(7)) ? Colors.white : Editorial.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) => setModal(() => selectedRepeat
                  ..clear()
                  ..addAll([6, 7])),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: isoDayNames.map((d) {
              final on = selectedRepeat.contains(d.$1);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: GestureDetector(
                    onTap: () => setModal(() {
                      if (on) {
                        selectedRepeat.remove(d.$1);
                      } else {
                        selectedRepeat.add(d.$1);
                      }
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: on ? Editorial.orange : AppColors.canvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: on ? Editorial.orange : AppColors.divider),
                      ),
                      child: Center(
                        child: Text(
                          d.$2,
                          style: AppText.label(size: 10.5, weight: FontWeight.w800, color: on ? Colors.white : Editorial.ink),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: locCtrl,
            decoration: const InputDecoration(
              fillColor: AppColors.canvas,
              labelText: 'Lokasi (opsional)',
              prefixIcon: Icon(Icons.place_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: notesCtrl,
            decoration: const InputDecoration(
              fillColor: AppColors.canvas,
              labelText: 'Catatan tambahan (opsional)',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('Warna: ', style: AppText.label(size: 12, color: Editorial.ink)),
              const SizedBox(width: 8),
              ...colorChoices.map((hex) {
                final c = Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));
                return GestureDetector(
                  onTap: () => setModal(() => colorHex = hex),
                  child: Container(
                    width: 28,
                    height: 28,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colorHex == hex ? Editorial.ink : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 16),
          GradientPillButton(
            label: existing == null ? 'Simpan Agenda' : 'Simpan Perubahan',
            gradient: const LinearGradient(colors: [Editorial.ink, Color(0xFF2D2F3B)]),
            onTap: () {
              final title = titleCtrl.text.trim();
              if (title.isEmpty) return;
              final sorted = selectedRepeat.toList()..sort();
              final rep = sorted.join(',');
              if (existing == null) {
                store.addEvent(
                  title: title,
                  notes: notesCtrl.text,
                  eventDate: fmtYmd(date),
                  startTime: startTime,
                  endTime: endTime,
                  location: locCtrl.text,
                  colorHex: colorHex,
                  repeatDays: rep,
                );
              } else {
                store.updateEvent(existing.copyWith(
                  title: title,
                  notes: notesCtrl.text,
                  eventDate: fmtYmd(date),
                  startTime: startTime,
                  endTime: endTime,
                  location: locCtrl.text,
                  colorHex: colorHex,
                  repeatDays: rep,
                ));
              }
              Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    ),
  );
}
