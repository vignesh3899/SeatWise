import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Typed access to environment variables loaded from the bundled `.env` asset.
///
/// Keys are never hardcoded in source. If a key is missing the getters return
/// an empty string and [isConfigured] reports what is available so the UI can
/// warn the user instead of failing with an opaque 401.
class Env {
  Env._();

  static String _get(String key) => dotenv.maybeGet(key)?.trim() ?? '';

  // --- Third-party API keys ------------------------------------------------
  //
  // SECURITY: anything inside the bundled `.env` asset can be extracted from
  // the APK, so provider keys must NOT live there for release builds.
  //  * Release builds never read keys on the device. Every call goes through
  //    the Cloud Functions proxy, which holds the keys as Firebase secrets.
  //  * Debug builds may use keys passed at build time with
  //    `--dart-define-from-file=config/dev_keys.json` (git-ignored, never
  //    bundled). For convenience, keys still in `.env` also work in debug.

  static const String _defineOrs = String.fromEnvironment('OPEN_ROUTE_API_KEY');
  static const String _defineWeather =
      String.fromEnvironment('OPEN_WEATHER_API_KEY');
  static const String _defineCellId =
      String.fromEnvironment('OPENCELLID_API_KEY');

  static String _debugKey(String defined, String name) {
    if (kReleaseMode) return '';
    return defined.isNotEmpty ? defined : _get(name);
  }

  static String get openRouteApiKey =>
      _debugKey(_defineOrs, 'OPEN_ROUTE_API_KEY');
  static String get openWeatherApiKey =>
      _debugKey(_defineWeather, 'OPEN_WEATHER_API_KEY');
  static String get openCellIdApiKey =>
      _debugKey(_defineCellId, 'OPENCELLID_API_KEY');
  static String get firebaseProjectId => _get('FIREBASE_PROJECT_ID');
  static String get firebaseApiKey => _get('FIREBASE_API_KEY');

  /// True when third-party calls go through the Cloud Functions proxy.
  /// Always true in release builds; opt-in for debug with `USE_SERVER_PROXY=true`.
  static bool get useServerProxy =>
      kReleaseMode || _get('USE_SERVER_PROXY').toLowerCase() == 'true';

  /// When true the app prefers the deployed Cloud Function for recommendations.
  static bool get useCloudEngine =>
      _get('USE_CLOUD_ENGINE').toLowerCase() == 'true';

  static bool get hasRoutingKey => openRouteApiKey.isNotEmpty;
  static bool get hasWeatherKey => openWeatherApiKey.isNotEmpty;
  static bool get hasOpenCellIdKey => openCellIdApiKey.isNotEmpty;

  /// Whether each capability can work (via the proxy or a local debug key).
  static bool get routingAvailable => useServerProxy || hasRoutingKey;
  static bool get weatherAvailable => useServerProxy || hasWeatherKey;
  static bool get towersAvailable => useServerProxy || hasOpenCellIdKey;

  /// Names of secret keys found in the bundled `.env` (should be empty for
  /// anything you ship).
  static List<String> get secretsInBundledEnv => [
        for (final k in const [
          'OPEN_ROUTE_API_KEY',
          'OPEN_WEATHER_API_KEY',
          'OPENCELLID_API_KEY',
        ])
          if (_get(k).isNotEmpty) k,
      ];

  /// Loads the `.env` file. Safe to call once during startup; if the file is
  /// absent (e.g. first checkout) it loads empty so the app still boots.
  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      dotenv.testLoad(fileInput: '');
    }
  }
}
