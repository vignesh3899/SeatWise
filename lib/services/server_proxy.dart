import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';

import '../core/exceptions.dart';

/// Calls the SeatWise Cloud Functions that hold the third-party API keys
/// (routing, weather, cell towers). The functions require a signed-in user and
/// Firebase App Check, apply per-user rate limits and never reveal a key.
class ServerProxy {
  ServerProxy({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  /// Calls [name] with [data] and returns the JSON object it answers with.
  Future<Map<String, dynamic>> call(
    String name,
    Map<String, dynamic> data, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    try {
      final result = await _functions
          .httpsCallable(name, options: HttpsCallableOptions(timeout: timeout))
          .call<Object?>(data);
      // Callable results hold loosely typed maps; round-trip to plain JSON.
      final decoded = jsonDecode(jsonEncode(result.data));
      if (decoded is Map<String, dynamic>) return decoded;
      throw ParseException('Unexpected response from $name.');
    } on FirebaseFunctionsException catch (e) {
      throw ApiException(
        _friendly(e),
        statusCode: _httpStatus(e.code),
      );
    }
  }

  static String _friendly(FirebaseFunctionsException e) {
    switch (e.code) {
      case 'resource-exhausted':
        return 'Too many requests. Please wait a moment and try again.';
      case 'unauthenticated':
        return 'Please sign in again.';
      case 'failed-precondition':
        return e.message ?? 'The service is not configured yet.';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'The service is unreachable right now.';
      default:
        return e.message ?? 'The request failed (${e.code}).';
    }
  }

  static int? _httpStatus(String code) => switch (code) {
        'resource-exhausted' => 429,
        'unauthenticated' => 401,
        'permission-denied' => 403,
        'invalid-argument' => 400,
        'not-found' => 404,
        'unavailable' => 503,
        'deadline-exceeded' => 504,
        _ => null,
      };
}
