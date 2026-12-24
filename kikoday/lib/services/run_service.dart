import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class RunSplit {
  final int km;
  final int sec;
  final double? lat;
  final double? lng;

  const RunSplit({required this.km, required this.sec, this.lat, this.lng});

  String get formatted {
    final m = sec ~/ 60;
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  factory RunSplit.fromMap(Map<dynamic, dynamic> m) => RunSplit(
        km: (m['km'] as num?)?.toInt() ?? 1,
        sec: (m['sec'] as num?)?.toInt() ?? 360,
        lat: (m['lat'] as num?)?.toDouble(),
        lng: (m['lng'] as num?)?.toDouble(),
      );
}

class LocalWorkoutRecord {
  final String id;
  final String title;
  final String mode;
  final int elapsedSeconds;
  final double distanceKm;
  final int calories;
  final int steps;
  final int createdAt;
  final String trackJson;
  final String splitsJson;

  const LocalWorkoutRecord({
    required this.id,
    required this.title,
    required this.mode,
    required this.elapsedSeconds,
    required this.distanceKm,
    required this.calories,
    required this.steps,
    required this.createdAt,
    required this.trackJson,
    required this.splitsJson,
  });

  factory LocalWorkoutRecord.fromJson(Map<String, dynamic> j) => LocalWorkoutRecord(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? 'Aktivitas').toString(),
        mode: (j['mode'] ?? 'run').toString(),
        elapsedSeconds: (j['elapsedSeconds'] as num?)?.toInt() ?? 0,
        distanceKm: (j['distanceKm'] as num?)?.toDouble() ?? 0.0,
        calories: (j['calories'] as num?)?.toInt() ?? 0,
        steps: (j['steps'] as num?)?.toInt() ?? 0,
        createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
        trackJson: (j['trackJson'] ?? '[]').toString(),
        splitsJson: (j['splitsJson'] ?? '[]').toString(),
      );
}

class RunSnapshot {
  final String runId;
  final String title;
  final String mode; // run | walk
  final double targetKm;
  final int targetMinutes;
  final int elapsedSeconds;
  final double distanceKm;
  final int calories;
  final int steps;
  final int paceSecPerKm;
  final double progress;
  final String gpsStatus;
  final double accuracyM;
  final double speedMs;
  final String trackJson;
  final String splitsJson;
  final List<List<double>> trackPoints;
  final List<RunSplit> splits;
  final bool running;
  final bool paused;
  final bool rustEngine;

  const RunSnapshot({
    this.runId = '',
    this.title = 'Sesi Lari',
    this.mode = 'run',
    this.targetKm = 4.0,
    this.targetMinutes = 25,
    this.elapsedSeconds = 0,
    this.distanceKm = 0.0,
    this.calories = 0,
    this.steps = 0,
    this.paceSecPerKm = 0,
    this.progress = 0.0,
    this.gpsStatus = 'Mencari GPS...',
    this.accuracyM = -1.0,
    this.speedMs = 0.0,
    this.trackJson = '[]',
    this.splitsJson = '[]',
    this.trackPoints = const [],
    this.splits = const [],
    this.running = false,
    this.paused = false,
    this.rustEngine = false,
  });

  String get paceFormatted {
    if (paceSecPerKm <= 0) return '--:--';
    final m = paceSecPerKm ~/ 60;
    final s = (paceSecPerKm % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  static List<List<double>> _parseTrack(String raw) {
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list
            .whereType<List>()
            .where((p) => p.length >= 2)
            .map((p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()])
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  static List<RunSplit> _parseSplits(String raw) {
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list.whereType<Map>().map(RunSplit.fromMap).toList();
      }
    } catch (_) {}
    return const [];
  }

  factory RunSnapshot.fromMap(Map<dynamic, dynamic> m) {
    final tJson = (m['trackJson'] ?? '[]').toString();
    final sJson = (m['splitsJson'] ?? '[]').toString();
    return RunSnapshot(
      runId: (m['runId'] ?? '').toString(),
      title: (m['title'] ?? 'Sesi Lari').toString(),
      mode: (m['mode'] ?? 'run').toString(),
      targetKm: (m['targetKm'] as num?)?.toDouble() ?? 4.0,
      targetMinutes: (m['targetMinutes'] as num?)?.toInt() ?? 25,
      elapsedSeconds: (m['elapsedSeconds'] as num?)?.toInt() ?? 0,
      distanceKm: (m['distanceKm'] as num?)?.toDouble() ?? 0.0,
      calories: (m['calories'] as num?)?.toInt() ?? 0,
      steps: (m['steps'] as num?)?.toInt() ?? 0,
      paceSecPerKm: (m['paceSecPerKm'] as num?)?.toInt() ?? 0,
      progress: (m['progress'] as num?)?.toDouble() ?? 0.0,
      gpsStatus: (m['gpsStatus'] ?? 'Mencari GPS...').toString(),
      accuracyM: (m['accuracyM'] as num?)?.toDouble() ?? -1.0,
      speedMs: (m['speedMs'] as num?)?.toDouble() ?? 0.0,
      trackJson: tJson,
      splitsJson: sJson,
      trackPoints: _parseTrack(tJson),
      splits: _parseSplits(sJson),
      running: m['running'] == true,
      paused: m['paused'] == true,
      rustEngine: m['rustEngine'] == true,
    );
  }
}

/// Bridge to native Android GPS Foreground Service (`BalayRunService`).
/// Keeps ALL OpenStreetMap GPS routes & splits strictly on-device (ZERO DB bloat!).
class RunService {
  static const MethodChannel _ch = MethodChannel('balay/run');
  static const EventChannel _events = EventChannel('balay/run_events');

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Stream<RunSnapshot> watchTicks() {
    if (!isAndroidNative) return const Stream.empty();
    return _events.receiveBroadcastStream().map((ev) {
      if (ev is Map) return RunSnapshot.fromMap(ev);
      return const RunSnapshot();
    });
  }

  static Future<RunSnapshot> getState() async {
    if (!isAndroidNative) return const RunSnapshot();
    try {
      final res = await _ch.invokeMapMethod<dynamic, dynamic>('getRunState');
      if (res != null) return RunSnapshot.fromMap(res);
    } catch (_) {}
    return const RunSnapshot();
  }

  static Future<void> startRun({
    required String runId,
    required String title,
    required String mode,
    required double targetKm,
    required int targetMinutes,
    int initialSeconds = 0,
  }) async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('startRun', {
        'runId': runId,
        'title': title,
        'mode': mode,
        'targetKm': targetKm,
        'targetMinutes': targetMinutes,
        'initialSeconds': initialSeconds,
      });
    } catch (_) {}
  }

  static Future<void> setMode(String mode) async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('setMode', {'mode': mode});
    } catch (_) {}
  }

  static Future<void> pauseRun() async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('pauseRun');
    } catch (_) {}
  }

  static Future<void> resumeRun() async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('resumeRun');
    } catch (_) {}
  }

  static Future<RunSnapshot> stopRun() async {
    if (!isAndroidNative) return const RunSnapshot();
    try {
      final res = await _ch.invokeMapMethod<dynamic, dynamic>('stopRun');
      if (res != null) return RunSnapshot.fromMap(res);
    } catch (_) {}
    return const RunSnapshot();
  }

  static Future<List<LocalWorkoutRecord>> getLocalHistory() async {
    if (!isAndroidNative) return const [];
    try {
      final raw = await _ch.invokeMethod<String>('getLocalHistory') ?? '[]';
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(LocalWorkoutRecord.fromJson)
            .toList();
      }
    } catch (_) {}
    return const [];
  }
}
