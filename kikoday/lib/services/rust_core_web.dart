// Pure-Dart fallback for Web (paired with balay_core.wasm) and non-FFI targets.
import 'dart:math' as math;
import 'rust_core_types.dart';

const double _earthRadiusM = 6371000.0;

class RustCore {
  RustCore._();

  static bool get isNativeLoaded => false;
  static int get apiLevel => 13;
  static String get engineLabel => 'WASM-ready';

  static double haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final rLat1 = lat1 * math.pi / 180.0;
    final rLat2 = lat2 * math.pi / 180.0;
    final a = math.pow(math.sin(dLat / 2.0), 2) +
        math.cos(rLat1) * math.cos(rLat2) * math.pow(math.sin(dLon / 2.0), 2);
    final c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(math.max(0.0, 1.0 - a)));
    return _earthRadiusM * c;
  }

  static double gpsStepDeltaM({
    required double prevLat,
    required double prevLng,
    required int prevMs,
    required double lat,
    required double lng,
    required int curMs,
    required double accuracyM,
    bool isWalk = false,
  }) {
    if (!accuracyM.isFinite || accuracyM <= 0 || accuracyM > 28.0) return -1.0;
    final deltaM = haversineMeters(prevLat, prevLng, lat, lng);
    final dtSec = math.max(0.5, (curMs - prevMs) / 1000.0);
    final calcSpeed = deltaM / dtSec;
    if (deltaM < math.max(2.2, accuracyM * 0.42)) return -1.0;
    if (calcSpeed > (isWalk ? 6.0 : 12.0)) return -1.0;
    return deltaM;
  }

  static double sugarTeaspoons(int sugarG) =>
      ((sugarG / 4.2) * 10.0).round() / 10.0;

  static String sugarStatus(int sugarG, {int targetG = 25}) {
    final safe = targetG.clamp(10, 100).toDouble();
    final ratio = math.max(0, sugarG) / safe;
    if (ratio >= 1.0) return 'berlebih';
    if (ratio >= 0.72) return 'waspada';
    return 'aman';
  }

  static int estimateCalories(double distanceM, {bool isWalk = false}) {
    final factor = isWalk ? 46.0 : 62.0;
    return math.max(0, ((distanceM / 1000.0) * factor).round());
  }

  static int estimateSteps(double distanceM, {bool isWalk = false}) {
    final perKm = isWalk ? 1320.0 : 1120.0;
    return math.max(0, ((distanceM / 1000.0) * perKm).round());
  }

  static int paceSecPerKm(int elapsedSec, double distanceM, double speedMs) {
    final distKm = distanceM / 1000.0;
    if (distKm >= 0.02) return (elapsedSec / distKm).round().clamp(150, 1800);
    if (speedMs > 0.6) return (1000.0 / speedMs).round().clamp(150, 1800);
    return 0;
  }

  static List<List<double>> simplifyRoute(
    List<List<double>> points, {
    double epsilonM = 3.0,
  }) {
    if (points.length <= 2) return points;
    final keep = List<bool>.filled(points.length, false);
    keep[0] = true;
    keep[points.length - 1] = true;
    _dpRecurse(points, 0, points.length - 1, epsilonM.clamp(0.5, 50.0), keep);
    final out = <List<double>>[];
    for (var i = 0; i < points.length; i++) {
      if (keep[i]) out.add(points[i]);
    }
    return out;
  }

  static void _dpRecurse(
    List<List<double>> pts,
    int start,
    int end,
    double eps,
    List<bool> keep,
  ) {
    if (end <= start + 1) return;
    var maxD = 0.0;
    var idx = start;
    for (var i = start + 1; i < end; i++) {
      final d = _perpDistM(pts[i], pts[start], pts[end]);
      if (d > maxD) {
        maxD = d;
        idx = i;
      }
    }
    if (maxD > eps) {
      keep[idx] = true;
      _dpRecurse(pts, start, idx, eps, keep);
      _dpRecurse(pts, idx, end, eps, keep);
    }
  }

  static double _perpDistM(List<double> p, List<double> a, List<double> b) {
    final meanLat = math.cos(((a[0] + b[0]) * 0.5) * math.pi / 180.0);
    const mLat = 111320.0;
    final mLng = 111320.0 * meanLat;
    final ax = a[1] * mLng, ay = a[0] * mLat;
    final bx = b[1] * mLng, by = b[0] * mLat;
    final px = p[1] * mLng, py = p[0] * mLat;
    final dx = bx - ax, dy = by - ay;
    final lenSq = dx * dx + dy * dy;
    if (lenSq < 1e-6) {
      return math.sqrt(math.pow(px - ax, 2) + math.pow(py - ay, 2));
    }
    final t = (((px - ax) * dx + (py - ay) * dy) / lenSq).clamp(0.0, 1.0);
    final cx = ax + t * dx, cy = ay + t * dy;
    return math.sqrt(math.pow(px - cx, 2) + math.pow(py - cy, 2));
  }

  static bool _any(String s, List<String> words) => words.any(s.contains);

  static QuickNutrition analyzeNutrition(String foodText, {int sugarTarget = 25}) {
    final trimmed = foodText.trim();
    final l = trimmed.toLowerCase();
    var cal = 260, carb = 30, sugar = 3, pro = 10, fat = 8, fib = 2, sodium = 290, score = 7;

    if (_any(l, ['nasi', 'mie', 'kwetiau', 'bihun', 'roti', 'kentang', 'pasta', 'lontong'])) {
      cal += 210; carb += 44; sodium += 210;
    }
    if (_any(l, ['ayam', 'ikan', 'telur', 'daging', 'rendang', 'sate', 'tempe', 'tahu', 'bakso', 'udang'])) {
      cal += 165; pro += 21; fat += 8; sodium += 260;
    }
    if (_any(l, ['goreng', 'padang', 'soto', 'seblak', 'instan', 'keripik', 'santan'])) {
      fat += 10; sodium += 420; score -= 1;
    }
    if (_any(l, ['es teh', 'teh manis']) && !_any(l, ['tawar', 'tanpa gula'])) {
      cal += 95; carb += 22; sugar += 19; score -= 1;
    }
    if (_any(l, ['boba', 'brown sugar', 'thai tea', 'milk tea', 'cendol'])) {
      cal += 250; carb += 48; sugar += 34; score -= 2;
    }
    if (_any(l, ['kopi susu', 'latte', 'caramel', 'frappe', 'cappuccino manis'])) {
      cal += 155; carb += 21; sugar += 16; fat += 4;
    }
    if (_any(l, ['soda', 'cola', 'sirup', 'jus manis', 'donat', 'kue', 'cake', 'martabak', 'cokelat', 'es krim'])) {
      cal += 195; carb += 35; sugar += 26; score -= 2;
    }
    if (_any(l, ['sayur', 'salad', 'buah', 'apel', 'pisang', 'alpukat', 'brokoli', 'bayam', 'oatmeal'])) {
      fib += 5; sugar += 4; score += 2;
    }
    if (_any(l, ['tawar', 'tanpa gula', 'zero', 'air putih', 'less sugar'])) {
      sugar = math.max(0, sugar - 12); score += 1;
    }

    score = score.clamp(1, 10);
    final gly = sugar >= 18 ? 'tinggi' : (sugar >= 8 ? 'sedang' : 'rendah');
    final mt = _any(l, ['sarapan', 'bubur', 'oatmeal', 'roti'])
        ? 'sarapan'
        : (_any(l, ['es teh', 'boba', 'kopi', 'donat', 'kue', 'pisang', 'buah']) &&
                !_any(l, ['nasi', 'mie', 'bakso', 'ayam', 'soto']))
            ? 'camilan'
            : (l.contains('malam') ? 'malam' : 'siang');
    final tsp = sugarTeaspoons(sugar);
    final display = trimmed.isEmpty
        ? 'Makanan harian'
        : trimmed[0].toUpperCase() + trimmed.substring(1);

    return QuickNutrition(
      name: display,
      calories: cal.clamp(10, 5000),
      carbsG: carb.clamp(0, 800),
      sugarG: sugar.clamp(0, 300),
      proteinG: pro.clamp(0, 400),
      fatG: fat.clamp(0, 400),
      fiberG: fib.clamp(0, 150),
      sodiumMg: sodium.clamp(0, 6000),
      healthScore: score,
      glycemicLevel: gly,
      mealType: mt,
      sugarTeaspoons: tsp,
      sugarStatus: sugarStatus(sugar, targetG: sugarTarget),
      sugarWarning: sugar >= 18
          ? 'Gula cukup tinggi (~$tsp sdt). Kurangi minuman manis hari ini!'
          : '',
      computedByRust: false,
    );
  }

  static bool mentionsBot(String text) {
    final l = text.toLowerCase();
    return ['@balay', '@kiko', '@stella', '@wendy', '@emily', '@bot'].any(l.contains);
  }

  static BotIntent parseBotAction(String text, {bool isGroup = false}) {
    final l = text
        .replaceAll(RegExp(r'@(balay|kiko|stella|wendy|emily|bot)\b', caseSensitive: false), '')
        .toLowerCase()
        .trim();
    if (_any(l, ['rekap', 'summary', 'ringkasan', 'laporan', 'status'])) {
      return const BotIntent(action: 'summary');
    }
    if (_any(l, ['jadwal makan', 'kapan makan', 'jam makan'])) {
      return const BotIntent(action: 'mealSchedule');
    }
    if (_any(l, ['ajak lari', 'lari bareng', 'poll lari']) ||
        (isGroup && _any(l, ['lari', 'jogging']))) {
      return const BotIntent(action: 'addRun', targetKm: 4.0);
    }
    if (_any(l, ['sudah makan', 'udah makan', 'habis makan', 'sarapan', 'nyemil', 'makan '])) {
      final mt = _any(l, ['sarapan', 'pagi'])
          ? 'sarapan'
          : (_any(l, ['camil', 'nyemil']) ? 'camilan' : (l.contains('malam') ? 'malam' : 'siang'));
      return BotIntent(action: 'logMeal', mealType: mt);
    }
    if (_any(l, ['minum', 'air putih', 'gelas'])) {
      final m = RegExp(r'\b(\d+)\b').firstMatch(l);
      final q = (int.tryParse(m?.group(1) ?? '1') ?? 1).clamp(1, 10);
      return BotIntent(action: 'addWater', waterGlasses: q);
    }
    if (_any(l, ['lari', 'jogging'])) {
      return const BotIntent(action: 'addRun', targetKm: 4.0);
    }
    if (_any(l, ['catat', 'note', 'tambah', 'ingetin', 'ingatkan', 'beli', 'tugas'])) {
      return const BotIntent(action: 'addNote');
    }
    return const BotIntent(action: 'none');
  }
}
