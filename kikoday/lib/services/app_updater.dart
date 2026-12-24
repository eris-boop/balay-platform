import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class AppVersionInfo {
  final String version;
  final int build;
  final String apkUrl;
  final double apkSizeMb;
  final bool forceUpdate;
  final String releasedAt;
  final List<String> changelog;

  const AppVersionInfo({
    required this.version,
    required this.build,
    required this.apkUrl,
    this.apkSizeMb = 52.0,
    this.forceUpdate = false,
    this.releasedAt = '',
    this.changelog = const [],
  });

  factory AppVersionInfo.fromJson(Map<String, dynamic> j) => AppVersionInfo(
    version: (j['version'] ?? '6.0.0').toString(),
    build: (j['build'] as num?)?.toInt() ?? 6,
    apkUrl:
        (j['apkUrl'] ??
                'https://humble-lavenderblush-eagle-95.hostingersite.com/downloads/Balay-latest.apk')
            .toString(),
    apkSizeMb: (j['apkSizeMb'] as num?)?.toDouble() ?? 52.0,
    forceUpdate: j['forceUpdate'] == true,
    releasedAt: (j['releasedAt'] ?? '').toString(),
    changelog: ((j['changelog'] as List?) ?? const [])
        .map((e) => '$e')
        .toList(),
  );
}

class UpdateProgress {
  final int progress; // 0..100
  final int downloaded;
  final int total;
  final String status; // idle, downloading, installing, error

  const UpdateProgress({
    this.progress = 0,
    this.downloaded = 0,
    this.total = 0,
    this.status = 'idle',
  });
}

/// Self-hosted Android APK Auto-Updater backed by `GET /api/app/version`
/// and native Kotlin `FileProvider` streaming installer.
class AppUpdater {
  static const String currentVersion = '13.0.0';
  static const int currentBuild = 13;
  static const String versionEndpoint =
      'https://humble-lavenderblush-eagle-95.hostingersite.com/api/app/version';
  static const String latestApkUrl =
      'https://humble-lavenderblush-eagle-95.hostingersite.com/downloads/Balay-latest.apk';

  static const MethodChannel _method = MethodChannel('balay/updater');
  static const EventChannel _events = EventChannel('balay/updater_progress');

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<({String versionName, int versionCode})>
  getInstalledVersion() async {
    if (!isAndroidNative) {
      return (versionName: currentVersion, versionCode: currentBuild);
    }
    try {
      final res = await _method.invokeMapMethod<String, dynamic>(
        'getAppVersion',
      );
      return (
        versionName: (res?['versionName'] ?? currentVersion).toString(),
        versionCode: (res?['versionCode'] as num?)?.toInt() ?? currentBuild,
      );
    } catch (_) {
      return (versionName: currentVersion, versionCode: currentBuild);
    }
  }

  static Future<AppVersionInfo?> fetchLatest() async {
    try {
      final res = await http
          .get(
            Uri.parse(
              '$versionEndpoint?t=${DateTime.now().millisecondsSinceEpoch}',
            ),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic> && data['ok'] == true) {
          return AppVersionInfo.fromJson(data);
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<
    ({
      bool hasUpdate,
      AppVersionInfo? latest,
      String installedVersion,
      int installedBuild,
    })
  >
  checkForUpdate() async {
    final installed = await getInstalledVersion();
    final latest = await fetchLatest();
    final hasUpdate = latest != null && latest.build > installed.versionCode;
    return (
      hasUpdate: hasUpdate,
      latest: latest,
      installedVersion: installed.versionName,
      installedBuild: installed.versionCode,
    );
  }

  static Stream<UpdateProgress> watchProgress() {
    if (!isAndroidNative) return const Stream.empty();
    return _events.receiveBroadcastStream().map((ev) {
      if (ev is Map) {
        return UpdateProgress(
          progress: (ev['progress'] as num?)?.toInt() ?? 0,
          downloaded: (ev['downloaded'] as num?)?.toInt() ?? 0,
          total: (ev['total'] as num?)?.toInt() ?? 0,
          status: (ev['status'] ?? 'idle').toString(),
        );
      }
      return const UpdateProgress();
    });
  }

  /// Returns 'installing', 'need_permission', or throws an error string.
  static Future<String> downloadAndInstall(String url) async {
    if (!isAndroidNative) {
      final uri = Uri.parse(url);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return 'browser';
    }
    final status = await _method.invokeMethod<String>('downloadAndInstall', {
      'url': url,
    });
    return status ?? 'installing';
  }

  static Future<void> openInBrowser(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }
}
