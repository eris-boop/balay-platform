import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class UploadedAttachment {
  final String url;
  final String name;
  final String mime;
  final int sizeBytes;
  final String kind; // 'image' | 'file'
  final String ext;

  const UploadedAttachment({
    required this.url,
    required this.name,
    required this.mime,
    required this.sizeBytes,
    required this.kind,
    required this.ext,
  });

  factory UploadedAttachment.fromMap(Map<dynamic, dynamic> m) => UploadedAttachment(
        url: (m['url'] ?? '').toString(),
        name: (m['name'] ?? 'file').toString(),
        mime: (m['mime'] ?? 'application/octet-stream').toString(),
        sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
        kind: (m['kind'] ?? 'file').toString(),
        ext: (m['ext'] ?? '').toString(),
      );
}

class ChatAttachmentService {
  static const MethodChannel _ch = MethodChannel('balay/files');
  static const String uploadEndpoint =
      'https://humble-lavenderblush-eagle-95.hostingersite.com/api/uploads';

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Picks a photo or document (max 10 MB) natively on Android and uploads directly to server.
  /// Returns `(attachment, error, cancelled)`.
  static Future<({UploadedAttachment? attachment, String? error, bool cancelled})>
      pickAndUpload({required String kind, required String token}) async {
    if (!isAndroidNative) {
      return (
        attachment: null,
        error: 'Kirim foto & file hingga 10 MB tersedia di aplikasi Android Balay.',
        cancelled: false,
      );
    }
    try {
      final res = await _ch.invokeMapMethod<dynamic, dynamic>('pickAndUpload', {
        'kind': kind,
        'token': token,
        'uploadUrl': uploadEndpoint,
      });
      if (res == null) {
        return (attachment: null, error: 'Gagal memilih file.', cancelled: false);
      }
      if (res['cancelled'] == true) {
        return (attachment: null, error: null, cancelled: true);
      }
      if (res['ok'] == true && res['attachment'] is Map) {
        return (
          attachment: UploadedAttachment.fromMap(res['attachment'] as Map),
          error: null,
          cancelled: false,
        );
      }
      return (
        attachment: null,
        error: (res['error'] ?? 'Gagal mengunggah file.').toString(),
        cancelled: false,
      );
    } catch (e) {
      return (attachment: null, error: 'Error upload: $e', cancelled: false);
    }
  }
}
