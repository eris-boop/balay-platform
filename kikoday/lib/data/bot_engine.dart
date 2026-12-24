import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/app_models.dart';
import '../services/rust_core.dart';

/// Output from the smart bot parser — can include side-effects to apply
/// directly on AppStore (log meal, add note, schedule run, add water, poll).
class BotReply {
  final String text;
  final ChatActionCard? card;
  final MealLog? mealToLog;
  final NoteItem? noteToAdd;
  final RunSession? runToAdd;
  final int waterDelta;
  final int xpReward;

  const BotReply({
    required this.text,
    this.card,
    this.mealToLog,
    this.noteToAdd,
    this.runToAdd,
    this.waterDelta = 0,
    this.xpReward = 0,
  });
}

class BotEngine {
  BotEngine._();

  static final RegExp _timeRegex = RegExp(r'\b([01]?\d|2[0-3])[:.]([0-5]\d)\b');
  static final RegExp _kmRegex = RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:km|kilo)\b', caseSensitive: false);
  static final RegExp _minRegex = RegExp(r'(\d+)\s*(?:menit|mnt|min)\b', caseSensitive: false);
  static final RegExp _glassRegex = RegExp(r'(\d+)\s*(?:gelas|cup)\b', caseSensitive: false);

  static bool mentionsBot(String text, CoachProfile coach) {
    if (RustCore.mentionsBot(text)) return true;
    return text.toLowerCase().contains('@${coach.handle.toLowerCase()}');
  }

  static String stripMentions(String text) {
    return text
        .replaceAll(RegExp(r'@(balay|kiko|stella|wendy|emily|bot)\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _newId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}';

  static BotReply processLocal({
    required String rawInput,
    required CoachProfile coach,
    required bool isGroup,
    required String userName,
    required int mealCountToday,
    required int mealTarget,
    required int totalCaloriesToday,
    required int waterGlasses,
    required int waterTarget,
    required List<NoteItem> notes,
    required List<MealScheduleSlot> mealSchedule,
    required List<RunSession> runs,
  }) {
    final cleaned = stripMentions(rawInput);
    final lower = cleaned.toLowerCase();
    final timeMatch = _timeRegex.firstMatch(cleaned);
    final parsedTime = timeMatch != null
        ? '${timeMatch.group(1)!.padLeft(2, '0')}:${timeMatch.group(2)!}'
        : null;

    // 1. Rekap / Summary / Progress
    if (_hasAny(lower, ['rekap', 'summary', 'ringkasan', 'status', 'progres', 'laporan', 'hari ini ngapain'])) {
      final doneNotes = notes.where((n) => n.done).length;
      final nextRun = runs.where((r) => !r.completed).isNotEmpty
          ? runs.where((r) => !r.completed).first
          : null;
      return BotReply(
        text: isGroup
            ? 'Ini rekap harian ${userName.split(' ').first} biar satu grup makin semangat! 🔥'
            : 'Ini rekap aktivitas kamu hari ini. Pertahankan ritmenya ya! ✨',
        card: ChatActionCard(
          kind: MessageCardKind.summary,
          title: 'REKAP HARI INI',
          subtitle: 'Update langsung oleh ${coach.name}',
          badge: '$doneNotes/${notes.length} NOTE',
          lines: [
            '🍽️ Makan: $mealCountToday / $mealTarget kali ($totalCaloriesToday kkal)',
            '💧 Air minum: $waterGlasses / $waterTarget gelas',
            '📝 Catatan selesai: $doneNotes dari ${notes.length}',
            if (nextRun != null)
              '🏃 Lari berikutnya: ${nextRun.dayLabel} ${nextRun.timeLabel} • ${nextRun.targetKm} km',
          ],
        ),
        xpReward: 10,
      );
    }

    // 2. Group Run Poll / Ajak Lari
    if (_hasAny(lower, ['ajak lari', 'lari bareng', 'poll lari', 'undang lari']) ||
        (isGroup && _hasAny(lower, ['lari', 'jogging', 'run']))) {
      final km = _parseKm(cleaned) ?? 4.0;
      final time = parsedTime ?? '17:00';
      final day = lower.contains('besok')
          ? 'Besok'
          : (lower.contains('sabtu') ? 'Sabtu' : (lower.contains('minggu') ? 'Minggu' : 'Hari ini'));
      final run = RunSession(
        id: _newId('r'),
        title: isGroup ? 'Lari Bareng Grup' : 'Sesi Lari Baru',
        dayLabel: day,
        timeLabel: time,
        targetKm: km,
        targetMinutes: (km * 7.5).round().clamp(15, 120),
        location: lower.contains('gbk') ? 'GBK Loop' : 'Taman Kota',
      );
      return BotReply(
        text: isGroup
            ? 'Gaspol! Polling lari bareng udah aku bikin di grup ini. Tap "Ikut!" buat RSVP ya! 🏃'
            : 'Siap! Jadwal lari baru udah aku masukin ke daftar Lari kamu. Semangat! 🏃',
        runToAdd: run,
        card: ChatActionCard(
          kind: isGroup ? MessageCardKind.runPoll : MessageCardKind.runAdded,
          title: isGroup ? 'AJAK LARI BARENG' : 'JADWAL LARI DITAMBAH',
          subtitle: '$day • $time • $km km (${run.location})',
          badge: isGroup ? 'RSVP' : 'LARI',
          linkedTime: time,
          linkedKm: km,
          pollJoinedIds: isGroup ? const ['me'] : const [],
        ),
        xpReward: 15,
      );
    }

    // 3. Jadwal Makan
    if (_hasAny(lower, ['jadwal makan', 'kapan makan', 'jam makan'])) {
      final lines = mealSchedule
          .map((s) => '${s.enabled ? "⏰" : "🔕"} ${s.timeLabel} • ${s.type.label} (${s.menuHint})')
          .toList();
      return BotReply(
        text: 'Ini jadwal makanmu hari ini. Hari ini kamu udah makan $mealCountToday dari $mealTarget kali ya!',
        card: ChatActionCard(
          kind: MessageCardKind.plan,
          title: 'JADWAL MAKAN',
          subtitle: 'Sudah makan $mealCountToday / $mealTarget kali',
          badge: '$mealCountToday/$mealTarget',
          lines: lines,
        ),
      );
    }

    // 4. Catat Makan (Log meal)
    if (_hasAny(lower, ['sudah makan', 'udah makan', 'habis makan', 'makan ', 'sarapan', 'nyemil', 'camilan', 'dinner', 'lunch'])) {
      final type = _detectMealType(lower, mealCountToday);
      var foodName = cleaned
          .replaceAll(
            RegExp(r'\b(aku|saya|gue|gw|sudah|udah|baru|habis|barusan|tolong|catat|makan|pagi|siang|malam|tadi|dong|ya|nih|sama)\b', caseSensitive: false),
            '',
          )
          .replaceAll(RegExp(r'^\s*[:,-]+\s*'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (foodName.length < 2) {
        foodName = type.label;
      } else {
        foodName = foodName[0].toUpperCase() + foodName.substring(1);
      }
      final cal = _estimateCalories(foodName, type);
      final meal = MealLog(
        id: _newId('ml'),
        type: type,
        name: foodName,
        calories: cal,
        loggedAt: DateTime.now(),
      );
      final newCount = mealCountToday + 1;
      return BotReply(
        text: 'Noted! "$foodName" udah masuk hitungan makan hari ini. Sekarang total $newCount/$mealTarget kali makan! 🍽️',
        mealToLog: meal,
        card: ChatActionCard(
          kind: MessageCardKind.mealLogged,
          title: 'MAKAN TERCATAT +1',
          subtitle: '${type.label} • $foodName',
          badge: '~$cal kkal',
          lines: ['Total hari ini: $newCount / $mealTarget kali makan'],
        ),
        xpReward: 15,
      );
    }

    // 5. Minum air
    if (_hasAny(lower, ['minum', 'air putih', 'hidrasi', 'gelas'])) {
      final match = _glassRegex.firstMatch(lower);
      final qty = int.tryParse(match?.group(1) ?? '') ?? 1;
      final newWater = (waterGlasses + qty).clamp(0, 20);
      return BotReply(
        text: 'Mantap! +$qty gelas air putih tercatat. Sekarang $newWater/$waterTarget gelas hari ini! 💧',
        waterDelta: qty,
        card: ChatActionCard(
          kind: MessageCardKind.mealLogged,
          title: 'HIDRASI +$qty GELAS',
          subtitle: 'Progres air putih hari ini',
          badge: '$newWater/$waterTarget',
        ),
        xpReward: 5,
      );
    }

    // 6. Schedule Run (DM / Bot direct)
    if (_hasAny(lower, ['lari', 'jogging', 'joging', 'sprint', 'run'])) {
      final km = _parseKm(cleaned) ?? 3.5;
      final minMatch = _minRegex.firstMatch(cleaned);
      final mins = int.tryParse(minMatch?.group(1) ?? '') ?? (km * 7.5).round().clamp(15, 120);
      final time = parsedTime ?? '17:00';
      final day = lower.contains('besok') ? 'Besok' : 'Hari ini';
      final run = RunSession(
        id: _newId('r'),
        title: 'Lari $day',
        dayLabel: day,
        timeLabel: time,
        targetKm: km,
        targetMinutes: mins,
        location: 'Taman Kota',
      );
      return BotReply(
        text: 'Siap! Aku udah jadwalkan lari $km km ($mins mnt) $day jam $time. Jangan lupa stretching dulu ya! 🏃',
        runToAdd: run,
        card: ChatActionCard(
          kind: MessageCardKind.runAdded,
          title: 'JADWAL LARI BARU',
          subtitle: '$day • $time • $km km • $mins menit',
          badge: 'TERJADWAL',
          linkedTime: time,
          linkedKm: km,
        ),
        xpReward: 15,
      );
    }

    // 7. Tambah Catatan / Todo / Pengingat
    if (_hasAny(lower, ['catat', 'note', 'tambah', 'ingetin', 'ingatkan', 'remind', 'todo', 'beli', 'jadwal', 'tugas', 'mau '])) {
      var task = cleaned
          .replaceAll(
            RegExp(r'\b(tolong|bantu|catat|catetin|note|tambah|tambahkan|ingetin|ingatkan|remind|dong|ya|hari ini|aku|mau|buat)\b', caseSensitive: false),
            '',
          )
          .replaceAll(_timeRegex, '')
          .replaceAll(RegExp(r'\bjam\b', caseSensitive: false), '')
          .replaceAll(RegExp(r'^\s*[:,-]+\s*'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (task.length < 2) task = 'Catatan baru dari ${coach.name}';
      task = task[0].toUpperCase() + task.substring(1);

      final cat = _hasAny(lower, ['beli', 'belanja', 'indomaret', 'buah'])
          ? NoteCategory.belanja
          : _hasAny(lower, ['kerja', 'meeting', 'tugas', 'laporan', 'slide', 'kuliah'])
              ? NoteCategory.kerja
              : _hasAny(lower, ['vitamin', 'obat', 'olahraga', 'sehat', 'tidur'])
                  ? NoteCategory.kesehatan
                  : NoteCategory.harian;

      final note = NoteItem(
        id: _newId('n'),
        title: task,
        timeLabel: parsedTime ?? '',
        category: cat,
        important: _hasAny(lower, ['penting', 'urgent', 'wajib']),
        createdAt: DateTime.now(),
      );
      return BotReply(
        text: 'Beres! Catatan "$task" udah aku simpen di daftar hari ini. ✅',
        noteToAdd: note,
        card: ChatActionCard(
          kind: MessageCardKind.noteAdded,
          title: 'CATATAN TERSIMPAN',
          subtitle: parsedTime != null ? '$task • Jam $parsedTime' : task,
          badge: cat.label.toUpperCase(),
        ),
        xpReward: 10,
      );
    }

    // 8. Bagi tugas / bantuan rencana
    if (_hasAny(lower, ['bantu atur', 'rencana', 'plan', 'tips', 'rekomendasi', 'menu', 'saran'])) {
      return BotReply(
        text: 'Ini saran rencana simpel buat sisa harimu biar seimbang:',
        card: ChatActionCard(
          kind: MessageCardKind.plan,
          title: 'SARAN ${coach.name}',
          subtitle: 'Biar hari makin produktif',
          badge: 'TIPS',
          lines: const [
            '1. Selesaikan 1 catatan prioritas paling atas dulu',
            '2. Minum 1 gelas air tiap 2 jam',
            '3. Pemanasan 5 menit sebelum sesi lari sore',
            '4. Jangan skip makan malam ringan sebelum jam 20:00',
          ],
        ),
        xpReward: 5,
      );
    }

    // Default friendly reply + command hints
    return BotReply(
      text: isGroup
          ? 'Aku ${coach.name}, siap bantu grup ini! Tag @${coach.handle} diikuti perintah kayak:\n• "ajak lari 17:00 5 km"\n• "rekap hari ini"\n• "catat bawa air minum"'
          : 'Sip! Aku denger kok 😊 Kalau mau aku bantu langsung, coba bilang:\n• "sudah makan nasi goreng"\n• "catat jam 16:00 beli sayur"\n• "lari besok 06:30 4 km"\n• "rekap hari ini"',
    );
  }

  /// Optional live Gemini call when the user configures an API key in Settings.
  /// Gracefully returns null on any network/key failure so local bot always responds.
  static Future<String?> tryGeminiReply({
    required String apiKey,
    required CoachProfile coach,
    required String prompt,
    required String contextSummary,
  }) async {
    if (apiKey.trim().isEmpty) return null;
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${Uri.encodeComponent(apiKey.trim())}',
      );
      final body = jsonEncode({
        'contents': [
          {
            'parts': [
              {
                'text':
                    'Kamu adalah ${coach.name}, maskot asisten harian ramah berbahasa Indonesia santai di aplikasi Balay. '
                    'Jawab singkat (maks 3 kalimat), ceria, dan praktis.\n'
                    'Konteks hari ini: $contextSummary\n'
                    'Pesan pengguna: $prompt',
              }
            ]
          }
        ]
      });
      final resp = await http
          .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final candidates = data['candidates'] as List?;
      if (candidates == null || candidates.isEmpty) return null;
      final parts = candidates.first['content']?['parts'] as List?;
      if (parts == null || parts.isEmpty) return null;
      return parts.first['text']?.toString().trim();
    } catch (_) {
      return null;
    }
  }

  static bool _hasAny(String s, List<String> keywords) =>
      keywords.any((k) => s.contains(k));

  static double? _parseKm(String text) {
    final m = _kmRegex.firstMatch(text);
    if (m == null) return null;
    return double.tryParse(m.group(1)!.replaceAll(',', '.'));
  }

  static MealType _detectMealType(String lower, int mealCountToday) {
    if (lower.contains('sarapan') || lower.contains('pagi')) return MealType.sarapan;
    if (lower.contains('siang') || lower.contains('lunch')) return MealType.siang;
    if (lower.contains('camil') || lower.contains('snack') || lower.contains('nyemil')) {
      return MealType.camilan;
    }
    if (lower.contains('malam') || lower.contains('dinner')) return MealType.malam;
    final hour = DateTime.now().hour;
    if (hour < 10) return MealType.sarapan;
    if (hour < 15) return MealType.siang;
    if (hour < 18) return mealCountToday >= 2 ? MealType.camilan : MealType.siang;
    return MealType.malam;
  }

  static int _estimateCalories(String name, MealType type) {
    final l = name.toLowerCase();
    if (l.contains('nasi goreng') || l.contains('mie goreng')) return 580;
    if (l.contains('bakso') || l.contains('soto')) return 440;
    if (l.contains('ayam') || l.contains('rendang')) return 560;
    if (l.contains('salad') || l.contains('buah') || l.contains('pisang')) return 180;
    if (l.contains('roti') || l.contains('oat')) return 320;
    if (l.contains('kopi') || l.contains('teh')) return 120;
    return type.defaultCalories;
  }
}

