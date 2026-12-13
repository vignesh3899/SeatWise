import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../core/exceptions.dart';
import '../utils/background.dart';

/// Thin wrapper around `package:http` that centralises timeouts, the required
/// User-Agent header for OSM services, and consistent error translation into
/// [ApiException]. Every service composes this instead of touching http directly.
class ApiClient {
  ApiClient({http.Client? client, Duration? timeout})
      : _client = client ?? http.Client(),
        _timeout = timeout ?? const Duration(seconds: 20);

  final http.Client _client;
  final Duration _timeout;

  Future<dynamic> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
    int retries = 0,
  }) async {
    return _send(
      () => _client.get(uri, headers: _headers(headers)),
      timeout: timeout,
      retries: retries,
    );
  }

  Future<dynamic> postJson(
    Uri uri, {
    Object? body,
    Map<String, String>? headers,
    Duration? timeout,
    int retries = 0,
  }) async {
    return _send(
      () => _client.post(
        uri,
        headers: _headers({'Content-Type': 'application/json', ...?headers}),
        body: body is String ? body : jsonEncode(body),
      ),
      timeout: timeout,
      retries: retries,
    );
  }

  /// POST for form-encoded bodies (Overpass expects `data=<query>`).
  Future<dynamic> postForm(
    Uri uri,
    Map<String, String> fields, {
    Duration? timeout,
    int retries = 0,
  }) async {
    return _send(
      () => _client.post(
        uri,
        headers: {
          'User-Agent': AppConstants.httpUserAgent,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: fields,
      ),
      timeout: timeout,
      retries: retries,
    );
  }

  Map<String, String> _headers(Map<String, String>? extra) => {
        'Accept': 'application/json',
        'User-Agent': AppConstants.httpUserAgent,
        ...?extra,
      };

  /// Statuses that public APIs (Overpass in particular) use to say "busy".
  static const _retryable = {429, 502, 503, 504};

  Future<dynamic> _send(
    Future<http.Response> Function() request, {
    Duration? timeout,
    int retries = 0,
  }) async {
    var attempt = 0;
    while (true) {
      late http.Response response;
      try {
        response = await request().timeout(timeout ?? _timeout);
      } on Exception catch (e) {
        if (attempt < retries) {
          attempt++;
          await Future<void>.delayed(Duration(seconds: 2 * attempt));
          continue;
        }
        throw ApiException('Request failed: $e');
      }

      if (_retryable.contains(response.statusCode) && attempt < retries) {
        attempt++;
        await Future<void>.delayed(Duration(seconds: 2 * attempt));
        continue;
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'HTTP ${response.statusCode}: ${_shorten(response.body)}',
          statusCode: response.statusCode,
        );
      }

      if (response.body.isEmpty) return <String, dynamic>{};
      try {
        return await decodeJson(response.body);
      } on FormatException catch (e) {
        throw ParseException('Invalid JSON response: ${e.message}');
      } catch (e) {
        // Errors rethrown from the background decoder.
        throw ParseException('Invalid JSON response.');
      }
    }
  }

  String _shorten(String body) =>
      body.length > 180 ? '${body.substring(0, 180)}…' : body;

  void dispose() => _client.close();
}
