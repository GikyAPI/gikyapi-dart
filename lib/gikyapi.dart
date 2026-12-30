/// Official zero-dependency Dart SDK for Giky API (https://gikyapi.com/).
library gikyapi;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Default production API origin for Giky API.
const String defaultBaseUrl = 'https://gikyapi.com';

/// Exception thrown when Giky API returns a non-2xx HTTP response.
class GikyApiException implements Exception {
  final int statusCode;
  final String message;
  final Object? body;

  GikyApiException(this.message, {this.statusCode = 0, this.body});

  @override
  String toString() => 'GikyApiException($statusCode): $message';
}

/// Zero-dependency HTTP client for Giky API (https://gikyapi.com/).
class GikyClient {
  final String apiKey;
  final String baseUrl;
  final HttpClient _http;

  GikyClient({
    String? apiKey,
    this.baseUrl = defaultBaseUrl,
    HttpClient? httpClient,
  })  : apiKey = apiKey ?? Platform.environment['GIKY_API_KEY'] ?? '',
        _http = httpClient ?? HttpClient();

  String _randomKey() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
    String? idempotencyKey,
  }) async {
    final uri = Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');
    final req = await _http.openUrl(method, uri);
    req.headers.set('Accept', 'application/json');
    req.headers.set('User-Agent', 'gikyapi-dart/1.0.0');
    if (auth) {
      if (apiKey.isEmpty) {
        throw GikyApiException('Missing GIKY_API_KEY', statusCode: 401);
      }
      req.headers.set('Authorization', 'Bearer $apiKey');
    }
    if (idempotencyKey != null) {
      req.headers.set('Idempotency-Key', idempotencyKey);
    }
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close();
    final raw = await utf8.decodeStream(res);
    final decoded = raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw GikyApiException('HTTP ${res.statusCode}', statusCode: res.statusCode, body: decoded);
    }
    return decoded is Map<String, dynamic> ? decoded : {'data': decoded};
  }

  /// Fetch public live catalog from GET /api/catalog (no API key required).
  Future<Map<String, dynamic>> listModels() => _request('GET', '/api/catalog', auth: false);

  /// Read prepaid wallet balance from GET /v1/balance.
  Future<Map<String, dynamic>> getBalance() => _request('GET', '/v1/balance');

  /// Create an async generation task via POST /v1/tasks.
  Future<Map<String, dynamic>> createTask({
    required String model,
    Map<String, dynamic> input = const {},
    String? operation,
    String? idempotencyKey,
  }) {
    final payload = <String, dynamic>{'model': model, 'input': input};
    if (operation != null) payload['operation'] = operation;
    return _request('POST', '/v1/tasks', body: payload, idempotencyKey: idempotencyKey ?? _randomKey());
  }

  /// Poll task status via GET /v1/tasks/{taskId}.
  Future<Map<String, dynamic>> getTask(String taskId) =>
      _request('GET', '/v1/tasks/${Uri.encodeComponent(taskId)}');

  void close() => _http.close();
}
