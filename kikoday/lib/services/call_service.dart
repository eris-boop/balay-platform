import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Native-bridged WebRTC voice calling engine backed by Hostinger MySQL signaling.
class CallService {
  static const MethodChannel _ch = MethodChannel('balay/call');
  static const EventChannel _events = EventChannel('balay/call_events');
  static const String callPageBase =
      'https://humble-lavenderblush-eagle-95.hostingersite.com/call/index.html';

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String buildCallUrl({
    required String token,
    required int callId,
    required String role, // 'caller' | 'callee'
    required String peerName,
  }) {
    final uri = Uri.parse(callPageBase).replace(queryParameters: {
      'token': token,
      'callId': '$callId',
      'role': role,
      'name': peerName,
      't': '${DateTime.now().millisecondsSinceEpoch}',
    });
    return uri.toString();
  }

  static Stream<Map<String, dynamic>> watchEvents() {
    if (!isAndroidNative) return const Stream.empty();
    return _events.receiveBroadcastStream().map((ev) {
      if (ev is Map) {
        return ev.map((k, v) => MapEntry('$k', v));
      }
      return <String, dynamic>{};
    });
  }

  static Future<String> startEngine(String url) async {
    if (!isAndroidNative) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return 'web_opened';
    }
    return await _ch.invokeMethod<String>('startCallEngine', {'url': url}) ?? 'started';
  }

  static Future<void> toggleMute() async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('toggleMute');
    } catch (_) {}
  }

  static Future<void> setSpeaker(bool on) async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('setSpeaker', {'on': on});
    } catch (_) {}
  }

  static Future<void> stopEngine() async {
    if (!isAndroidNative) return;
    try {
      await _ch.invokeMethod('stopCallEngine');
    } catch (_) {}
  }
}
