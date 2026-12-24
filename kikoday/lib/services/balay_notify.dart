import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';

/// Native Android system notifications, heads-up call alerts, and exact scheduled
/// meal/run/calendar alarms backed by `AlarmManager` + `BroadcastReceiver`.
class BalayNotify {
  static const MethodChannel _ch = MethodChannel('balay/notify');

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> requestPermissions() async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('requestPermissions');
    } catch (_) {}
  }

  static Future<bool> hasPermission() async {
    if (!isAndroidNative) return false;
    try {
      return await _ch.invokeMethod<bool>('hasNotificationPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> show({
    required String title,
    required String body,
    String channel = 'balay_reminders',
    int? id,
    bool isCall = false,
    int callId = 0,
    String callerName = '',
    String callerColor = '#98DCF5',
    int threadId = 0,
  }) async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('showNotification', {
        'channel': channel,
        'id': id ?? (DateTime.now().millisecondsSinceEpoch % 10000),
        'title': title,
        'body': body,
        'isCall': isCall,
        'callId': callId,
        'callerName': callerName,
        'callerColor': callerColor,
        'threadId': threadId,
      });
    } catch (_) {}
  }

  static Future<void> cancel(int id) async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('cancelNotification', {'id': id});
    } catch (_) {}
  }

  static Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    if (!isAndroidNative) return;
    if (when.isBefore(DateTime.now())) return;
    try {
      await _ch.invokeMethod('scheduleReminder', {
        'id': id,
        'title': title,
        'body': body,
        'triggerMillis': when.millisecondsSinceEpoch,
      });
    } catch (_) {}
  }

  static Future<void> startBackgroundPoll() async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('startBackgroundPoll');
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> consumeInitialAction() async {
    if (!isAndroidNative) return null;
    try {
      return await _ch.invokeMapMethod<String, dynamic>('consumeInitialAction');
    } catch (_) {
      return null;
    }
  }

  /// Schedules real phone alarm notifications for enabled meal slots and calendar events.
  static Future<void> syncSchedules({
    required List<MealScheduleSlot> mealSlots,
    required bool mealReminder,
    required List<CalendarEvent> events,
  }) async {
    if (!isAndroidNative) return;
    final now = DateTime.now();

    if (mealReminder) {
      for (var i = 0; i < mealSlots.length; i++) {
        final s = mealSlots[i];
        if (!s.enabled) continue;
        final parts = s.timeLabel.split(':');
        final hh = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 12;
        final mm = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
        var dt = DateTime(now.year, now.month, now.day, hh, mm);
        if (dt.isBefore(now)) dt = dt.add(const Duration(days: 1));
        await scheduleReminder(
          id: 2100 + i,
          title: 'Waktunya ${s.type.label}!',
          body: s.menuHint.isNotEmpty ? s.menuHint : 'Jangan lupa catat makan & cek gula hari ini.',
          when: dt,
        );
      }
    }

    for (var i = 0; i < events.length && i < 12; i++) {
      final ev = events[i];
      final d = DateTime.tryParse(ev.eventDate);
      if (d == null) continue;
      final parts = ev.startTime.split(':');
      final hh = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 9;
      final mm = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
      final target = DateTime(d.year, d.month, d.day, hh, mm);
      if (target.isAfter(now) && target.difference(now).inDays <= 7) {
        await scheduleReminder(
          id: 3100 + i,
          title: 'Jadwal: ${ev.title}',
          body: ev.location.isNotEmpty ? '${ev.startTime} • ${ev.location}' : '${ev.startTime} • Waktunya mulai!',
          when: target,
        );
      }
    }
  }
}
