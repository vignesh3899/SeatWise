import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'config/env.dart';
import 'firebase_options.dart';
import 'providers/providers.dart';
import 'utils/logger.dart';

/// Application entry point.
///
/// Order matters: bindings first, then environment + Firebase, then Crashlytics
/// error routing, and finally the widget tree inside a [ProviderScope] with the
/// initialised [SharedPreferences] injected as an override.
Future<void> main() async {
  await runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    await Env.load();

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // App Check proves requests come from the genuine SeatWise app (Play
    // Integrity on Android). The Cloud Functions that hold the API keys and
    // write community reports reject requests without a valid token. Debug
    // builds use the debug provider: register the token printed in logcat in
    // Firebase console > App Check > Apps > Manage debug tokens.
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider:
            kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
      );
    } catch (e, st) {
      Log.e('App Check could not be activated', error: e, stackTrace: st);
    }

    final leaked = Env.secretsInBundledEnv;
    if (leaked.isNotEmpty) {
      Log.d(
        'WARNING: ${leaked.join(', ')} found in the bundled .env. Anything in '
        '.env ships inside the APK. Remove them for release builds and use '
        '--dart-define-from-file=config/dev_keys.json for local debugging.',
      );
    }

    // Route uncaught Flutter + platform errors to Crashlytics (release only).
    if (!kDebugMode) {
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }

    await FirebaseAnalytics.instance
        .setAnalyticsCollectionEnabled(!kDebugMode);

    final prefs = await SharedPreferences.getInstance();

    runApp(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const SeatWiseApp(),
      ),
    );
  }, (error, stack) {
    Log.e('Uncaught zone error', error: error, stackTrace: stack);
    if (!kDebugMode) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    }
  });
}
