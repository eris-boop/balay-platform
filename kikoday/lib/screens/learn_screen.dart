import 'package:flutter/material.dart';
import '../data/language_curriculum.dart';
import '../models/app_models.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/mascot_painter.dart';
import '../widgets/motion_art.dart';

/// Duolingo-style 4-Language Hub (English / German / Japanese / Mandarin)
/// with Levels, Winding Lesson Path, 3D Flashcards, Word-Build Quizzes & Live AI Tutor!
class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String _selectedCode = 'en';

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final course = LanguageCourse.byCode(_selectedCode);
    final prog = store.progressFor(course.code);
    final doneCount = course.units.where((u) => prog.completedNodes.contains(u.id)).length;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Image 1 Left-screen inspired Periwinkle Hero Banner with FloatingDoodles!
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  decoration: BoxDecoration(
                    color: course.color,
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: Stack(
                    children: [
                      const Positioned.fill(child: FloatingDoodles()),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Editorial.ink,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${course.shortCode} • LEVEL ${prog.level}',
                                  style: AppText.label(size: 10.5, color: Colors.white, weight: FontWeight.w800),
                                ),
                              ),
                              CircularCountRing(
                                done: doneCount,
                                total: course.units.length,
                                size: 46,
                                fillColor: Editorial.ink,
                                textColor: Editorial.ink,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Belajar Bahasa\n${course.name} (${course.nativeName})',
                            style: AppText.display(size: 22, height: 1.08),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${prog.xp} XP • ${course.tagline}',
                                  style: AppText.body(
                                    size: 12.5,
                                    weight: FontWeight.w600,
                                    color: Editorial.ink.withValues(alpha: 0.78),
                                  ),
                                ),
                              ),
                              AnimatedMascot(
                                coach: store.activeCoachId,
                                pose: MascotPose.happy,
                                size: 68,
                                showLegs: false,
                                rimColor: Colors.white,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Weekly cap badges strip (exact Image 1 left screen!)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab']
                                  .asMap()
                                  .entries
                                  .map((e) {
                                final active = e.key == DateTime.now().weekday % 7;
                                return Column(
                                  children: [
                                    Text(e.value, style: AppText.label(size: 9.5, color: AppColors.inkMuted)),
                                    const SizedBox(height: 3),
                                    Container(
                                      width: 26,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        color: active
                                            ? Editorial.orange
                                            : (e.key <= DateTime.now().weekday % 7 ? Editorial.ink : AppColors.softGray),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.school_rounded,
                                        size: 14,
                                        color: e.key <= DateTime.now().weekday % 7 ? Colors.white : AppColors.inkLight,
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 4-Language Selector Grid (English / Deutsch / Jepang / Mandarin)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: LanguageCourse.all.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.85,
                  ),
                  itemBuilder: (_, i) {
                    final c = LanguageCourse.all[i];
                    final p = store.progressFor(c.code);
                    final d = c.units.where((u) => p.completedNodes.contains(u.id)).length;
                    final active = c.code == _selectedCode;
                    return SpringTap(
                      onTap: () => setState(() => _selectedCode = c.code),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: active ? c.color : AppColors.pearl,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: active ? Editorial.ink : AppColors.divider,
                            width: active ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(c.nativeName, style: AppText.h2(size: 16)),
                                  Text('Lv.${p.level} • ${p.xp} XP', style: AppText.label(size: 11, color: Editorial.ink.withValues(alpha: 0.72))),
                                ],
                              ),
                            ),
                            CircularCountRing(
                              done: d,
                              total: c.units.length,
                              size: 40,
                              fillColor: Editorial.ink,
                              textColor: Editorial.ink,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Live AI Language Tutor Banner (opens Image 1 right-screen Ribbon Orb Tutor!)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: SpringTap(
                  onTap: () => Navigator.of(context).push(
                    balayRoute(LanguageTutorScreen(course: course)),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Editorial.ink,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        const AiRibbonOrb(size: 56, active: true),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Tutor ${course.name}', style: AppText.h2(size: 16, color: Colors.white)),
                              Text(
                                'Latihan ngobrol, koreksi kalimat & kuis baru!',
                                style: AppText.label(size: 11.5, color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: Editorial.orange, borderRadius: BorderRadius.circular(999)),
                          child: Text('Mulai', style: AppText.label(size: 12, color: Colors.white, weight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Duolingo-style Skill Path Nodes
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text('JALUR BELAJAR', style: AppText.display(size: 17)),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              sliver: SliverList.separated(
                itemCount: course.units.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final unit = course.units[i];
                  final cleared = prog.completedNodes.contains(unit.id);
                  final unlocked = i == 0 || prog.completedNodes.contains(course.units[i - 1].id);
                  return StaggeredEntrance(
                    index: i,
                    child: SpringTap(
                      onTap: () => Navigator.of(context).push(
                        balayRoute(LessonSessionScreen(course: course, unit: unit)),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cleared
                              ? AppColors.mintSoft
                              : unlocked
                                  ? Editorial.ink
                                  : AppColors.pearl,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: cleared
                                    ? Editorial.mint
                                    : unlocked
                                        ? course.color
                                        : Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                cleared ? Icons.check_rounded : unit.icon,
                                color: Editorial.ink,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    unit.title,
                                    style: AppText.h2(
                                      size: 16,
                                      color: cleared || !unlocked ? Editorial.ink : Colors.white,
                                    ),
                                  ),
                                  Text(
                                    '${unit.subtitle} • ${unit.cards.length} kartu • ${unit.questions.length} kuis',
                                    style: AppText.label(
                                      size: 11.5,
                                      color: cleared || !unlocked ? AppColors.inkMuted : Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 16,
                              color: cleared || !unlocked ? Editorial.ink : Colors.white,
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
}

/// Interactive Duolingo-style Lesson Session (3D Flashcard Flip + Quiz + Word Builder!)
class LessonSessionScreen extends StatefulWidget {
  final LanguageCourse course;
  final LangUnit unit;

  const LessonSessionScreen({super.key, required this.course, required this.unit});

  @override
  State<LessonSessionScreen> createState() => _LessonSessionScreenState();
}

class _LessonSessionScreenState extends State<LessonSessionScreen> {
  int _step = 0; // 0..cards-1 flashcards, then questions
  bool _flipped = false;
  int _hearts = 5;
  int _correct = 0;
  int? _pickedOption;
  bool? _wasRight;
  final List<String> _builtWords = [];

  int get _totalSteps => widget.unit.cards.length + widget.unit.questions.length;

  void _next(AppStore store) async {
    if (_step + 1 >= _totalSteps) {
      final earned = 20 + _correct * 10;
      await store.completeLanguageUnit(
        langCode: widget.course.code,
        unitId: widget.unit.id,
        xpEarned: earned,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showCongratsDialog(
        context,
        title: 'Unit Selesai!',
        message: 'Keren banget! Kamu dapat +$earned XP untuk Bahasa ${widget.course.name}!',
      );
      return;
    }
    setState(() {
      _step++;
      _flipped = false;
      _pickedOption = null;
      _wasRight = null;
      _builtWords.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    final isCard = _step < widget.unit.cards.length;
    final progress = (_step + 1) / _totalSteps;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            children: [
              // Top bar: Close + Progress + Hearts
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Editorial.ink),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 9,
                        backgroundColor: AppColors.softGray,
                        valueColor: AlwaysStoppedAnimation(widget.course.color),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Row(
                    children: [
                      const Icon(Icons.favorite_rounded, color: Color(0xFFFF4D6D), size: 20),
                      const SizedBox(width: 4),
                      Text('$_hearts', style: AppText.h2(size: 15)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),

              Expanded(
                child: isCard
                    ? _buildFlashcard(widget.unit.cards[_step])
                    : _buildQuestion(widget.unit.questions[_step - widget.unit.cards.length]),
              ),

              if (_wasRight != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _wasRight! ? AppColors.mintSoft : AppColors.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _wasRight!
                        ? 'Benar! ${widget.unit.questions[_step - widget.unit.cards.length].explanation}'
                        : 'Kurang tepat. ${widget.unit.questions[_step - widget.unit.cards.length].explanation}',
                    style: AppText.body(
                      size: 13,
                      weight: FontWeight.w700,
                      color: _wasRight! ? AppColors.mintDeep : AppColors.danger,
                    ),
                  ),
                ),

              GradientPillButton(
                label: isCard
                    ? (_flipped ? 'Lanjut' : 'Lihat Arti')
                    : (_wasRight != null
                        ? 'Lanjut'
                        : (widget.unit.questions[_step - widget.unit.cards.length].isWordBuild ? 'Cek Jawaban' : 'Pilih Jawaban')),
                gradient: LinearGradient(
                  colors: [Editorial.ink, Editorial.ink.withValues(alpha: 0.85)],
                ),
                onTap: () {
                  if (isCard) {
                    if (!_flipped) {
                      setState(() => _flipped = true);
                    } else {
                      _next(store);
                    }
                  } else if (_wasRight != null) {
                    _next(store);
                  } else {
                    final q = widget.unit.questions[_step - widget.unit.cards.length];
                    if (q.isWordBuild && _builtWords.isNotEmpty) {
                      final ok = _builtWords.join(' ') == q.targetWords.join(' ');
                      setState(() {
                        _wasRight = ok;
                        if (ok) {
                          _correct++;
                          store.sparkles.burst();
                        } else {
                          _hearts = (_hearts - 1).clamp(1, 5);
                        }
                      });
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFlashcard(LangCardItem card) {
    return GestureDetector(
      onTap: () => setState(() => _flipped = !_flipped),
      child: Center(
        child: FlipCard3D(
          showBack: _flipped,
          front: Container(
            width: double.infinity,
            height: 360,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: widget.course.color,
              borderRadius: BorderRadius.circular(34),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('TAP UNTUK BALIK', style: AppText.label(size: 10.5, color: Editorial.ink.withValues(alpha: 0.6))),
                const SizedBox(height: 18),
                Text(
                  card.term,
                  textAlign: TextAlign.center,
                  style: AppText.display(size: 32, height: 1.15),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(999)),
                  child: Text(card.reading, style: AppText.body(size: 14, weight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          back: Container(
            width: double.infinity,
            height: 360,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Editorial.ink,
              borderRadius: BorderRadius.circular(34),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('ARTI', style: AppText.label(size: 10.5, color: Colors.white60)),
                const SizedBox(height: 10),
                Text(
                  card.meaning,
                  textAlign: TextAlign.center,
                  style: AppText.display(size: 27, color: Colors.white),
                ),
                const SizedBox(height: 22),
                Text(card.example, textAlign: TextAlign.center, style: AppText.body(size: 16, weight: FontWeight.w700, color: widget.course.color)),
                const SizedBox(height: 6),
                Text(card.exampleMeaning, textAlign: TextAlign.center, style: AppText.body(size: 13, color: Colors.white70)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuestion(LangQuestion q) {
    final store = AppStoreScope.of(context);
    return ListView(
      children: [
        Text(
          q.isWordBuild ? 'SUSUN KALIMAT' : 'PILIHAN GANDA',
          style: AppText.label(size: 11, weight: FontWeight.w800, color: AppColors.purple),
        ),
        const SizedBox(height: 8),
        Text(q.prompt, style: AppText.display(size: 22, height: 1.15)),
        const SizedBox(height: 22),
        if (q.isWordBuild) ...[
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 82),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.pearl,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.divider),
            ),
            child: _builtWords.isEmpty
                ? Center(child: Text('Tap kata di bawah sesuai urutan...', style: AppText.label(color: AppColors.inkLight)))
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _builtWords
                        .map((w) => ActionChip(
                              backgroundColor: Editorial.ink,
                              label: Text(w, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                              onPressed: _wasRight != null
                                  ? null
                                  : () => setState(() => _builtWords.remove(w)),
                            ))
                        .toList(),
                  ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 10,
            children: q.options.map((w) {
              final used = _builtWords.contains(w);
              return SpringTap(
                onTap: (used || _wasRight != null)
                    ? null
                    : () => setState(() => _builtWords.add(w)),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: used ? 0.35 : 1.0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.divider, width: 1.5),
                    ),
                    child: Text(w, style: AppText.body(size: 14, weight: FontWeight.w800)),
                  ),
                ),
              );
            }).toList(),
          ),
        ] else
          ...q.options.asMap().entries.map((entry) {
            final idx = entry.key;
            final opt = entry.value;
            final picked = _pickedOption == idx;
            final right = idx == q.correctIndex;
            Color bg = AppColors.pearl;
            Color border = AppColors.divider;
            if (_wasRight != null && picked) {
              bg = right ? AppColors.mintSoft : AppColors.danger.withValues(alpha: 0.12);
              border = right ? Editorial.mint : AppColors.danger;
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SpringTap(
                onTap: _wasRight != null
                    ? null
                    : () {
                        final ok = idx == q.correctIndex;
                        setState(() {
                          _pickedOption = idx;
                          _wasRight = ok;
                          if (ok) {
                            _correct++;
                            store.sparkles.burst();
                          } else {
                            _hearts = (_hearts - 1).clamp(1, 5);
                          }
                        });
                      },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: border, width: 1.6),
                  ),
                  child: Text(opt, style: AppText.body(size: 15, weight: FontWeight.w700)),
                ),
              ),
            );
          }),
      ],
    );
  }
}

/// Live Language Tutor Screen matching Image 1 right screen ("AI Assistant" + swirling Ribbon Orb!).
class LanguageTutorScreen extends StatefulWidget {
  final LanguageCourse course;

  const LanguageTutorScreen({super.key, required this.course});

  @override
  State<LanguageTutorScreen> createState() => _LanguageTutorScreenState();
}

class _LanguageTutorScreenState extends State<LanguageTutorScreen> {
  final _ctrl = TextEditingController();
  final List<(bool isBot, String text)> _messages = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _messages.add((
      true,
      'Halo! Aku Tutor Bahasa ${widget.course.name} (${widget.course.nativeName}). Mau latihan ngobrol, tanya cara baca, atau minta kuis baru?'
    ));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send(AppStore store, String text, {String mode = 'chat'}) async {
    final t = text.trim();
    if (t.isEmpty || _loading) return;
    _ctrl.clear();
    setState(() {
      _messages.add((false, t));
      _loading = true;
    });
    try {
      final res = await store.askLanguageTutor(
        langCode: widget.course.code,
        prompt: t,
        mode: mode,
      );
      if (res['quiz'] is Map<String, dynamic>) {
        final q = res['quiz'] as Map<String, dynamic>;
        final opts = ((q['options'] as List?) ?? []).map((e) => '$e').toList();
        final textReply = '${q['question']}\n${opts.asMap().entries.map((e) => "${String.fromCharCode(65 + e.key)}. ${e.value}").join('\n')}\n\nJawaban: ${String.fromCharCode(65 + ((q['answerIndex'] as num?)?.toInt() ?? 0))} — ${q['explanation'] ?? ''}';
        setState(() => _messages.add((true, textReply)));
      } else {
        setState(() => _messages.add((true, (res['reply'] ?? 'Siap, coba lagi ya!').toString())));
      }
      store.sparkles.burst();
    } catch (_) {
      setState(() => _messages.add((true, 'Koneksi sedang sibuk. Coba kirim ulang ya!')));
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text('Tutor ${widget.course.name}', style: AppText.h2(size: 17)),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: Column(
        children: [
          // Periwinkle swirling ribbon hero (exact Image 1 right screen!)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            padding: const EdgeInsets.symmetric(vertical: 16),
            width: double.infinity,
            decoration: BoxDecoration(
              color: Editorial.periwinkle,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                AiRibbonOrb(size: 108, active: _loading || true),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _loading ? 'Sedang menyiapkan jawaban...' : 'Tanya apa saja soal ${widget.course.name}!',
                    style: AppText.label(size: 11.5, color: Editorial.ink, weight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _messages.length + (_loading ? 1 : 0),
              itemBuilder: (_, i) {
                if (_loading && i == _messages.length) {
                  return const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.all(10),
                      child: TypingDots(color: Editorial.periwinkle),
                    ),
                  );
                }
                final m = _messages[i];
                return Align(
                  alignment: m.$1 ? Alignment.centerLeft : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 9),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                    decoration: BoxDecoration(
                      color: m.$1 ? AppColors.pearl : Editorial.ink,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      m.$2,
                      style: AppText.body(
                        size: 13.5,
                        color: m.$1 ? Editorial.ink : Colors.white,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Quick chips
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _TutorChip('Buat 1 kuis baru', () => _send(store, 'Buatkan 1 soal kuis level saya', mode: 'quiz')),
                _TutorChip('Cara perkenalan diri', () => _send(store, 'Ajarkan cara memperkenalkan diri singkat')),
                _TutorChip('Kosakata makan', () => _send(store, 'Berikan 5 kosakata tentang makan & minum')),
                _TutorChip('Kalimat untuk lari', () => _send(store, 'Bagaimana bilang besok aku mau lari sore?')),
              ],
            ),
          ),
          const SizedBox(height: 6),

          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      onSubmitted: (v) => _send(store, v),
                      decoration: const InputDecoration(
                        hintText: 'Tulis pertanyaan atau latihan kalimat...',
                        fillColor: AppColors.pearl,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SpringTap(
                    onTap: () => _send(store, _ctrl.text),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(color: Editorial.ink, shape: BoxShape.circle),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TutorChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _TutorChip(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: SpringTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: Editorial.ink,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(label, style: AppText.label(size: 11.5, color: Colors.white, weight: FontWeight.w700)),
        ),
      ),
    );
  }
}
