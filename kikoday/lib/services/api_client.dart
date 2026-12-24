import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Connects Balay (Android APK & Web) to the online cloud API.
/// Hardened for shaky mobile networks with clean Indonesian errors and 1x GET retry.
class BalayApiClient {
  static const String baseUrl =
      String.fromEnvironment('BALAY_API_URL', defaultValue: 'https://api.example.com/api');

  String? token;

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> get(String route, {Map<String, String>? query}) async {
    final uri = Uri.parse('$baseUrl/$route').replace(queryParameters: query);
    Object? lastErr;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final resp = await http
            .get(uri, headers: _headers())
            .timeout(const Duration(seconds: 15));
        return _decode(resp);
      } on BalayApiException {
        rethrow;
      } on TimeoutException {
        lastErr = BalayApiException(
          'Koneksi lambat atau timeout. Pastikan internet aktif lalu coba lagi.',
          isNetworkError: true,
        );
      } on http.ClientException {
        lastErr = BalayApiException(
          'Gagal terhubung ke server. Periksa jaringan internetmu.',
          isNetworkError: true,
        );
      } catch (e) {
        lastErr = BalayApiException(
          'Jaringan sedang bermasalah. Coba ulang sebentar lagi.',
          isNetworkError: true,
        );
      }
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
    }
    throw lastErr!;
  }

  Future<Map<String, dynamic>> post(String route, Map<String, dynamic> body) async {
    final uri = Uri.parse('$baseUrl/$route');
    try {
      final resp = await http
          .post(uri, headers: _headers(), body: jsonEncode(body))
          .timeout(const Duration(seconds: 26));
      return _decode(resp);
    } on BalayApiException {
      rethrow;
    } on TimeoutException {
      throw BalayApiException(
        'Waktu tunggu habis. Pastikan sinyal stabil lalu coba kirim ulang.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw BalayApiException(
        'Tidak bisa terhubung ke server. Periksa internet HP kamu.',
        isNetworkError: true,
      );
    }
  }

  Future<Map<String, dynamic>> put(String route, Map<String, dynamic> body) async {
    final uri = Uri.parse('$baseUrl/$route');
    try {
      final resp = await http
          .put(uri, headers: _headers(), body: jsonEncode(body))
          .timeout(const Duration(seconds: 18));
      return _decode(resp);
    } on BalayApiException {
      rethrow;
    } on TimeoutException {
      throw BalayApiException(
        'Koneksi lambat saat menyimpan perubahan. Coba lagi sebentar ya.',
        isNetworkError: true,
      );
    } on http.ClientException {
      throw BalayApiException(
        'Gagal terhubung ke server. Periksa internet HP kamu.',
        isNetworkError: true,
      );
    }
  }

  Map<String, dynamic> _decode(http.Response resp) {
    Map<String, dynamic>? data;
    if (resp.body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } on FormatException {
        throw BalayApiException(
          'Server sedang sibuk (${resp.statusCode}). Coba ulang sebentar lagi.',
          statusCode: resp.statusCode,
          isNetworkError: resp.statusCode >= 500,
        );
      }
    }
    if (resp.statusCode >= 400 || data == null || data['ok'] == false) {
      final serverMsg = data?['error']?.toString().trim();
      throw BalayApiException(
        (serverMsg != null && serverMsg.isNotEmpty)
            ? serverMsg
            : 'Permintaan gagal (${resp.statusCode}). Coba lagi.',
        statusCode: resp.statusCode,
        isNetworkError: resp.statusCode >= 502,
      );
    }
    return data;
  }
}

class BalayApiException implements Exception {
  final String message;
  final int statusCode;
  final bool isNetworkError;

  BalayApiException(
    this.message, {
    this.statusCode = 0,
    this.isNetworkError = false,
  });

  @override
  String toString() => message;
}
