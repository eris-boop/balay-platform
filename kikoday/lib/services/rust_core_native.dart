// Android native Dart FFI binding to libbalay_core.so (Rust balay-core v13).
// Includes GPS anti-drift filter, Douglas-Peucker route simplification,
// instant offline WHO Indonesian nutrition analyzer, and @balay intent parser.
// Falls back cleanly to identical pure-Dart math on non-arm64 emulators/tests.
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'rust_core_types.dart';

const double _earthRadiusM = 6371000.0;

typedef _AllocNative = ffi.Pointer<ffi.Uint8> Function(ffi.Size size);
typedef _AllocDart = ffi.Pointer<ffi.Uint8> Function(int size);
typedef _FreeNative = ffi.Void Function(ffi.Pointer<ffi.Uint8> ptr, ffi.Size size);
typedef _FreeDart = void Function(ffi.Pointer<ffi.Uint8> ptr, int size);

typedef _HaversineNative = ffi.Double Function(ffi.Double, ffi.Double, ffi.Double, ffi.Double);
typedef _HaversineDart = double Function(double, double, double, double);

typedef _GpsStepNative = ffi.Double Function(
  ffi.Double, ffi.Double, ffi.Int64,
  ffi.Double, ffi.Double, ffi.Int64,
  ffi.Double, ffi.Int32,
);
typedef _GpsStepDart = double Function(
  double, double, int,
  double, double, int,
  double, int,
);

typedef _TwoI32Native = ffi.Int32 Function(ffi.Int32, ffi.Int32);
typedef _TwoI32Dart = int Function(int, int);

typedef _OneI32Native = ffi.Int32 Function(ffi.Int32);
typedef _OneI32Dart = int Function(int);

typedef _EstimateNative = ffi.Uint32 Function(ffi.Double, ffi.Int32);
typedef _EstimateDart = int Function(double, int);

typedef _PaceNative = ffi.Uint32 Function(ffi.Uint32, ffi.Double, ffi.Double);
typedef _PaceDart = int Function(int, double, double);

typedef _SimplifyNative = ffi.Size Function(
  ffi.Pointer<ffi.Double>, ffi.Size, ffi.Double, ffi.Pointer<ffi.Double>, ffi.Size,
);
typedef _SimplifyDart = int Function(
  ffi.Pointer<ffi.Double>, int, double, ffi.Pointer<ffi.Double>, int,
);

typedef _NutritionNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8>, ffi.Size, ffi.Pointer<ffi.Int32>,
);
typedef _NutritionDart = int Function(
  ffi.Pointer<ffi.Uint8>, int, ffi.Pointer<ffi.Int32>,
);

typedef _MentionsNative = ffi.Int32 Function(ffi.Pointer<ffi.Uint8>, ffi.Size);
typedef _MentionsDart = int Function(ffi.Pointer<ffi.Uint8>, int);

typedef _BotActionNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8>, ffi.Size, ffi.Int32, ffi.Pointer<ffi.Int32>,
);
typedef _BotActionDart = int Function(
  ffi.Pointer<ffi.Uint8>, int, int, ffi.Pointer<ffi.Int32>,
);

typedef _ApiLevelNative = ffi.Uint32 Function();
typedef _ApiLevelDart = int Function();

class _NativeBindings {
  final _AllocDart alloc;
  final _FreeDart free;
  final _HaversineDart haversineM;
  final _GpsStepDart gpsStepDeltaM;
  final _OneI32Dart sugarTeaspoonsX10;
  final _TwoI32Dart sugarStatusCode;
  final _EstimateDart estimateCalories;
  final _EstimateDart estimateSteps;
  final _PaceDart paceSecPerKm;
  final _SimplifyDart simplifyRouteXy;
  final _NutritionDart analyzeNutritionPacked;
  final _MentionsDart mentionsBotUtf8;
  final _BotActionDart parseBotActionUtf8;
  final _ApiLevelDart coreApiLevel;

  _NativeBindings(ffi.DynamicLibrary lib)
      : alloc = lib.lookupFunction<_AllocNative, _AllocDart>('balay_alloc'),
        free = lib.lookupFunction<_FreeNative, _FreeDart>('balay_free'),
        haversineM = lib.lookupFunction<_HaversineNative, _HaversineDart>('balay_haversine_m'),
        gpsStepDeltaM = lib.lookupFunction<_GpsStepNative, _GpsStepDart>('balay_gps_step_delta_m'),
        sugarTeaspoonsX10 = lib.lookupFunction<_OneI32Native, _OneI32Dart>('balay_sugar_teaspoons_x10'),
        sugarStatusCode = lib.lookupFunction<_TwoI32Native, _TwoI32Dart>('balay_sugar_status_code'),
        estimateCalories = lib.lookupFunction<_EstimateNative, _EstimateDart>('balay_estimate_calories'),
        estimateSteps = lib.lookupFunction<_EstimateNative, _EstimateDart>('balay_estimate_steps'),
        paceSecPerKm = lib.lookupFunction<_PaceNative, _PaceDart>('balay_pace_sec_per_km'),
        simplifyRouteXy = lib.lookupFunction<_SimplifyNative, _SimplifyDart>('balay_simplify_route_xy'),
        analyzeNutritionPacked = lib.lookupFunction<_NutritionNative, _NutritionDart>('balay_analyze_nutrition_packed'),
        mentionsBotUtf8 = lib.lookupFunction<_MentionsNative, _MentionsDart>('balay_mentions_bot_utf8'),
        parseBotActionUtf8 = lib.lookupFunction<_BotActionNative, _BotActionDart>('balay_parse_bot_action_utf8'),
        coreApiLevel = lib.lookupFunction<_ApiLevelNative, _ApiLevelDart>('balay_core_api_level');
}

class RustCore {
  RustCore._();

  static bool _attempted = false;
  static _NativeBindings? _native;

  static _NativeBindings? _ensureLoaded() {
    if (_attempted) return _native;
    _attempted = true;
    if (!Platform.isAndroid) return null;
    try {
      final lib = ffi.DynamicLibrary.open('libbalay_core.so');
      _native = _NativeBindings(lib);
    } catch (_) {
      _native = null;
    }
    return _native;
  }

  static bool get isNativeLoaded => _ensureLoaded() != null;

  static int get apiLevel {
    final n = _ensureLoaded();
    if (n != null) return n.coreApiLevel();
    return 13;
  }

  static String get engineLabel => isNativeLoaded ? 'Rust Native' : 'Core Dart';

  static double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
    final n = _ensureLoaded();
    if (n != null) return n.haversineM(lat1, lon1, lat2, lon2);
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
    final n = _ensureLoaded();
    if (n != null) {
      return n.gpsStepDeltaM(prevLat, prevLng, prevMs, lat, lng, curMs, accuracyM, isWalk ? 1 : 0);
    }
    if (!accuracyM.isFinite || accuracyM <= 0 || accuracyM > 28.0) return -1.0;
    final deltaM = haversineMeters(prevLat, prevLng, lat, lng);
    final dtSec = math.max(0.5, (curMs - prevMs) / 1000.0);
    final calcSpeed = deltaM / dtSec;
    if (deltaM < math.max(2.2, accuracyM * 0.42)) return -1.0;
    if (calcSpeed > (isWalk ? 6.0 : 12.0)) return -1.0;
    return deltaM;
  }

  static double sugarTeaspoons(int sugarG) {
    final n = _ensureLoaded();
    if (n != null) return n.sugarTeaspoonsX10(sugarG) / 10.0;
    return ((sugarG / 4.2) * 10.0).round() / 10.0;
  }

  static String sugarStatus(int sugarG, {int targetG = 25}) {
    final n = _ensureLoaded();
    if (n != null) {
      final code = n.sugarStatusCode(sugarG, targetG);
      return code == 2 ? 'berlebih' : (code == 1 ? 'waspada' : 'aman');
    }
    final safe = targetG.clamp(10, 100).toDouble();
    final ratio = math.max(0, sugarG) / safe;
    if (ratio >= 1.0) return 'berlebih';
    if (ratio >= 0.72) return 'waspada';
    return 'aman';
  }

  static int estimateCalories(double distanceM, {bool isWalk = false}) {
    final n = _ensureLoaded();
    if (n != null) return n.estimateCalories(distanceM, isWalk ? 1 : 0);
    final factor = isWalk ? 46.0 : 62.0;
    return math.max(0, ((distanceM / 1000.0) * factor).round());
  }

  static int estimateSteps(double distanceM, {bool isWalk = false}) {
    final n = _ensureLoaded();
    if (n != null) return n.estimateSteps(distanceM, isWalk ? 1 : 0);
    final perKm = isWalk ? 1320.0 : 1120.0;
    return math.max(0, ((distanceM / 1000.0) * perKm).round());
  }

  static int paceSecPerKm(int elapsedSec, double distanceM, double speedMs) {
    final n = _ensureLoaded();
    if (n != null) return n.paceSecPerKm(math.max(0, elapsedSec), distanceM, speedMs);
    final distKm = distanceM / 1000.0;
    if (distKm >= 0.02) return (elapsedSec / distKm).round().clamp(150, 1800);
    if (speedMs > 0.6) return (1000.0 / speedMs).round().clamp(150, 1800);
    return 0;
  }

  /// Douglas-Peucker route simplification running natively in Rust on Android!
  static List<List<double>> simplifyRoute(
    List<List<double>> points, {
    double epsilonM = 3.0,
  }) {
    if (points.length <= 2) return points;
    final n = _ensureLoaded();
    if (n != null) {
      final count = points.length;
      final byteLen = count * 2 * 8;
      final inPtr = n.alloc(byteLen);
      final outPtr = n.alloc(byteLen);
      if (inPtr != ffi.nullptr && outPtr != ffi.nullptr) {
        try {
          final inD = inPtr.cast<ffi.Double>().asTypedList(count * 2);
          for (var i = 0; i < count; i++) {
            inD[i * 2] = points[i][0];
            inD[i * 2 + 1] = points[i][1];
          }
          final written = n.simplifyRouteXy(
            inPtr.cast<ffi.Double>(),
            count,
            epsilonM,
            outPtr.cast<ffi.Double>(),
            count,
          );
          final outD = outPtr.cast<ffi.Double>().asTypedList(written * 2);
          return List.generate(written, (i) => [outD[i * 2], outD[i * 2 + 1]]);
        } finally {
          n.free(inPtr, byteLen);
          n.free(outPtr, byteLen);
        }
      }
      if (inPtr != ffi.nullptr) n.free(inPtr, byteLen);
      if (outPtr != ffi.nullptr) n.free(outPtr, byteLen);
    }

    // Pure-Dart Douglas-Peucker fallback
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
    var maxD = 0.0, idx = start;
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
    return math.sqrt(math.pow(px - (ax + t * dx), 2) + math.pow(py - (ay + t * dy), 2));
  }

  /// Instant offline Indonesian WHO nutrition analyzer backed by Rust `libbalay_core.so`.
  static QuickNutrition analyzeNutrition(String foodText, {int sugarTarget = 25}) {
    final trimmed = foodText.trim();
    final n = _ensureLoaded();
    if (n != null && trimmed.isNotEmpty) {
      final encoded = utf8.encode(trimmed);
      final strPtr = n.alloc(encoded.length);
      final outPtr = n.alloc(10 * 4);
      if (strPtr != ffi.nullptr && outPtr != ffi.nullptr) {
        try {
          strPtr.asTypedList(encoded.length).setAll(0, encoded);
          final ok = n.analyzeNutritionPacked(strPtr, encoded.length, outPtr.cast<ffi.Int32>());
          if (ok == 1) {
            final vals = outPtr.cast<ffi.Int32>().asTypedList(10);
            final sugar = vals[2];
            final gly = vals[8] == 2 ? 'tinggi' : (vals[8] == 1 ? 'sedang' : 'rendah');
            final mt = switch (vals[9]) {
              0 => 'sarapan',
              2 => 'camilan',
              3 => 'malam',
              _ => 'siang',
            };
            final tsp = sugarTeaspoons(sugar);
            return QuickNutrition(
              name: trimmed[0].toUpperCase() + trimmed.substring(1),
              calories: vals[0],
              carbsG: vals[1],
              sugarG: sugar,
              proteinG: vals[3],
              fatG: vals[4],
              fiberG: vals[5],
              sodiumMg: vals[6],
              healthScore: vals[7],
              glycemicLevel: gly,
              mealType: mt,
              sugarTeaspoons: tsp,
              sugarStatus: sugarStatus(sugar, targetG: sugarTarget),
              sugarWarning: sugar >= 18
                  ? 'Gula cukup tinggi (~$tsp sdt). Kurangi minuman manis hari ini!'
                  : '',
              computedByRust: true,
            );
          }
        } finally {
          n.free(strPtr, encoded.length);
          n.free(outPtr, 10 * 4);
        }
      }
      if (strPtr != ffi.nullptr) n.free(strPtr, encoded.length);
      if (outPtr != ffi.nullptr) n.free(outPtr, 10 * 4);
    }

    // Pure-Dart fallback
    final l = trimmed.toLowerCase();
    bool any(List<String> w) => w.any(l.contains);
    var cal = 260, carb = 30, sugar = 3, pro = 10, fat = 8, fib = 2, sodium = 290, score = 7;
    if (any(['nasi', 'mie', 'kwetiau', 'bihun', 'roti', 'kentang', 'pasta', 'lontong'])) {
      cal += 210; carb += 44; sodium += 210;
    }
    if (any(['ayam', 'ikan', 'telur', 'daging', 'rendang', 'sate', 'tempe', 'tahu', 'bakso', 'udang'])) {
      cal += 165; pro += 21; fat += 8; sodium += 260;
    }
    if (any(['goreng', 'padang', 'soto', 'seblak', 'instan', 'keripik', 'santan'])) {
      fat += 10; sodium += 420; score -= 1;
    }
    if (any(['es teh', 'teh manis']) && !any(['tawar', 'tanpa gula'])) {
      cal += 95; carb += 22; sugar += 19; score -= 1;
    }
    if (any(['boba', 'brown sugar', 'thai tea', 'milk tea', 'cendol'])) {
      cal += 250; carb += 48; sugar += 34; score -= 2;
    }
    if (any(['kopi susu', 'latte', 'caramel', 'frappe', 'cappuccino manis'])) {
      cal += 155; carb += 21; sugar += 16; fat += 4;
    }
    if (any(['soda', 'cola', 'sirup', 'jus manis', 'donat', 'kue', 'cake', 'martabak', 'cokelat', 'es krim'])) {
      cal += 195; carb += 35; sugar += 26; score -= 2;
    }
    if (any(['sayur', 'salad', 'buah', 'apel', 'pisang', 'alpukat', 'brokoli', 'bayam', 'oatmeal'])) {
      fib += 5; sugar += 4; score += 2;
    }
    if (any(['tawar', 'tanpa gula', 'zero', 'air putih', 'less sugar'])) {
      sugar = math.max(0, sugar - 12); score += 1;
    }
    score = score.clamp(1, 10);
    final tsp = sugarTeaspoons(sugar);
    final gly = sugar >= 18 ? 'tinggi' : (sugar >= 8 ? 'sedang' : 'rendah');
    final mt = any(['sarapan', 'bubur', 'oatmeal', 'roti'])
        ? 'sarapan'
        : (any(['es teh', 'boba', 'kopi', 'donat', 'kue', 'pisang', 'buah']) &&
                !any(['nasi', 'mie', 'bakso', 'ayam', 'soto']))
            ? 'camilan'
            : (l.contains('malam') ? 'malam' : 'siang');
    return QuickNutrition(
      name: trimmed.isEmpty ? 'Makanan harian' : trimmed[0].toUpperCase() + trimmed.substring(1),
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
      sugarWarning: sugar >= 18 ? 'Gula cukup tinggi (~$tsp sdt). Kurangi minuman manis hari ini!' : '',
      computedByRust: false,
    );
  }

  static bool mentionsBot(String text) {
    final n = _ensureLoaded();
    if (n != null && text.isNotEmpty) {
      final encoded = utf8.encode(text);
      final strPtr = n.alloc(encoded.length);
      if (strPtr != ffi.nullptr) {
        try {
          strPtr.asTypedList(encoded.length).setAll(0, encoded);
          return n.mentionsBotUtf8(strPtr, encoded.length) == 1;
        } finally {
          n.free(strPtr, encoded.length);
        }
      }
    }
    final l = text.toLowerCase();
    return ['@balay', '@kiko', '@stella', '@wendy', '@emily', '@bot'].any(l.contains);
  }

  static BotIntent parseBotAction(String text, {bool isGroup = false}) {
    final n = _ensureLoaded();
    if (n != null && text.isNotEmpty) {
      final encoded = utf8.encode(text);
      final strPtr = n.alloc(encoded.length);
      final outPtr = n.alloc(4 * 4);
      if (strPtr != ffi.nullptr && outPtr != ffi.nullptr) {
        try {
          strPtr.asTypedList(encoded.length).setAll(0, encoded);
          final ok = n.parseBotActionUtf8(strPtr, encoded.length, isGroup ? 1 : 0, outPtr.cast<ffi.Int32>());
          if (ok == 1) {
            final v = outPtr.cast<ffi.Int32>().asTypedList(4);
            final act = switch (v[0]) {
              1 => 'summary',
              2 => 'mealSchedule',
              3 => 'logMeal',
              4 => 'addWater',
              5 => 'addRun',
              6 => 'addNote',
              _ => 'none',
            };
            final mt = switch (v[3]) {
              0 => 'sarapan',
              1 => 'siang',
              2 => 'camilan',
              3 => 'malam',
              _ => null,
            };
            return BotIntent(
              action: act,
              waterGlasses: v[1],
              targetKm: v[2] / 10.0,
              mealType: mt,
            );
          }
        } finally {
          n.free(strPtr, encoded.length);
          n.free(outPtr, 4 * 4);
        }
      }
      if (strPtr != ffi.nullptr) n.free(strPtr, encoded.length);
      if (outPtr != ffi.nullptr) n.free(outPtr, 4 * 4);
    }

    final l = text
        .replaceAll(RegExp(r'@(balay|kiko|stella|wendy|emily|bot)\b', caseSensitive: false), '')
        .toLowerCase()
        .trim();
    bool any(List<String> w) => w.any(l.contains);
    if (any(['rekap', 'summary', 'ringkasan', 'laporan', 'status'])) {
      return const BotIntent(action: 'summary');
    }
    if (any(['jadwal makan', 'kapan makan', 'jam makan'])) {
      return const BotIntent(action: 'mealSchedule');
    }
    if (any(['ajak lari', 'lari bareng', 'poll lari']) ||
        (isGroup && any(['lari', 'jogging']))) {
      return const BotIntent(action: 'addRun', targetKm: 4.0);
    }
    if (any(['sudah makan', 'udah makan', 'habis makan', 'sarapan', 'nyemil', 'makan '])) {
      final mt = any(['sarapan', 'pagi'])
          ? 'sarapan'
          : (any(['camil', 'nyemil']) ? 'camilan' : (l.contains('malam') ? 'malam' : 'siang'));
      return BotIntent(action: 'logMeal', mealType: mt);
    }
    if (any(['minum', 'air putih', 'gelas'])) {
      final m = RegExp(r'\b(\d+)\b').firstMatch(l);
      final q = (int.tryParse(m?.group(1) ?? '1') ?? 1).clamp(1, 10);
      return BotIntent(action: 'addWater', waterGlasses: q);
    }
    if (any(['lari', 'jogging'])) {
      return const BotIntent(action: 'addRun', targetKm: 4.0);
    }
    if (any(['catat', 'note', 'tambah', 'ingetin', 'ingatkan', 'beli', 'tugas'])) {
      return const BotIntent(action: 'addNote');
    }
    return const BotIntent(action: 'none');
  }
}
