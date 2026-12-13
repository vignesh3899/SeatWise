import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../engine/journey_tracker.dart';
import '../models/geo_coord.dart';
import '../models/journey_session.dart';
import '../models/live_journey.dart';
import '../models/route_context.dart';
import '../models/seat_recommendation.dart';
import '../services/location_service.dart';
import '../utils/formatters.dart';
import '../utils/journey_share.dart';
import '../utils/logger.dart';
import 'feature_providers.dart';
import 'providers.dart';

enum LiveStatus {
  idle,
  starting,
  tracking,
  arrived,
  needsPermission,
  permissionBlocked,
  locationOff,
  error,
}

@immutable
class LiveJourneyState {
  const LiveJourneyState({
    this.status = LiveStatus.idle,
    this.route,
    this.progress,
    this.message,
    this.gpsLost = false,
    this.notificationsAllowed = true,
    this.batterySaver = false,
  });

  final LiveStatus status;
  final RouteContext? route;
  final JourneyProgress? progress;
  final String? message;

  /// No GPS fix for [AppConstants.gpsStaleAfter].
  final bool gpsLost;
  final bool notificationsAllowed;

  /// Coarser, less frequent GPS fixes to save battery.
  final bool batterySaver;

  bool get isActive =>
      status == LiveStatus.starting || status == LiveStatus.tracking;

  LiveJourneyState copyWith({
    LiveStatus? status,
    RouteContext? route,
    JourneyProgress? progress,
    String? message,
    bool? gpsLost,
    bool? notificationsAllowed,
    bool? batterySaver,
  }) {
    return LiveJourneyState(
      status: status ?? this.status,
      route: route ?? this.route,
      progress: progress ?? this.progress,
      message: message ?? this.message,
      gpsLost: gpsLost ?? this.gpsLost,
      notificationsAllowed: notificationsAllowed ?? this.notificationsAllowed,
      batterySaver: batterySaver ?? this.batterySaver,
    );
  }
}

/// GPS journey tracking: progress along the route, ETA, arrival / off-route
/// notifications and a manual "send my progress" snapshot.
///
/// Reliability rules:
///  * GPS ALWAYS stops: on arrival, on Stop, on sign-out, when the provider is
///    disposed, and after a watchdog time limit even if nothing else happens.
///  * If the GPS stream fails it is restarted (3 attempts, growing delay)
///    before an error is shown.
///  * The journey is remembered on the device so it can be resumed after the
///    app is closed or killed (see [JourneySession]).
///
/// Positions are kept in memory only. Nothing is uploaded.
class LiveJourneyController extends Notifier<LiveJourneyState> {
  StreamSubscription<TrackedFix>? _subscription;
  Timer? _staleTimer;
  Timer? _watchdog;
  Timer? _retryTimer;
  JourneyTracker? _tracker;
  DateTime? _startedAt;
  DateTime? _lastSaved;
  int _restartAttempts = 0;

  bool _soonNotified = false;
  bool _arrivedNotified = false;
  bool _offRouteNotified = false;

  static const int _soonId = 101;
  static const int _arrivedId = 102;
  static const int _offRouteId = 103;
  static const int _maxRestartAttempts = 3;

  @override
  LiveJourneyState build() {
    ref.onDispose(() {
      _subscription?.cancel();
      _staleTimer?.cancel();
      _watchdog?.cancel();
      _retryTimer?.cancel();
    });
    // Signing out must never leave GPS running.
    ref.listen(currentUserProvider, (previous, next) {
      if (previous != null && next == null) {
        unawaited(stop());
      }
    });
    return const LiveJourneyState();
  }

  /// Starts (or resumes) tracking [route].
  Future<void> start(RouteContext route) async {
    if (state.isActive && state.route == route) return;
    await _teardown();

    if (!route.hasFullRoute) {
      state = LiveJourneyState(
        status: LiveStatus.error,
        route: route,
        message: 'The route is still loading. Try again in a moment.',
      );
      return;
    }

    final batterySaver = state.batterySaver;
    state = LiveJourneyState(
      status: LiveStatus.starting,
      route: route,
      batterySaver: batterySaver,
    );
    _soonNotified = false;
    _arrivedNotified = false;
    _offRouteNotified = false;
    _restartAttempts = 0;

    final location = ref.read(locationServiceProvider);
    final access = await location.ensureAccess();
    switch (access) {
      case LocationAccess.granted:
        break;
      case LocationAccess.denied:
        state = LiveJourneyState(
          status: LiveStatus.needsPermission,
          route: route,
          message: 'Location permission is needed to track your journey.',
          batterySaver: batterySaver,
        );
        return;
      case LocationAccess.deniedForever:
        state = LiveJourneyState(
          status: LiveStatus.permissionBlocked,
          route: route,
          message: 'Location permission is blocked. Enable it in Settings.',
          batterySaver: batterySaver,
        );
        return;
      case LocationAccess.serviceDisabled:
        state = LiveJourneyState(
          status: LiveStatus.locationOff,
          route: route,
          message: 'Turn on location services to track your journey.',
          batterySaver: batterySaver,
        );
        return;
    }

    // Notification permission is optional: tracking works without it.
    var notificationsAllowed = true;
    try {
      notificationsAllowed =
          await ref.read(notificationServiceProvider).requestPermission();
    } catch (e) {
      Log.d('Notification permission request failed: $e');
      notificationsAllowed = false;
    }

    _tracker = JourneyTracker(
      polyline: route.polyline,
      plannedDurationSeconds: route.durationSeconds,
    );
    _startedAt = DateTime.now();

    state = state.copyWith(
      status: LiveStatus.tracking,
      notificationsAllowed: notificationsAllowed,
    );

    _subscribe(route);
    _staleTimer = Timer.periodic(const Duration(seconds: 15), (_) => _checkStale());

    // Watchdog: whatever happens, tracking ends after twice the planned time
    // plus two hours (at most 24 h), so GPS can never run forever.
    final limit = Duration(
      seconds: math.min(
        (route.durationSeconds * 2).round() + 2 * 3600,
        24 * 3600,
      ),
    );
    _watchdog = Timer(limit, () {
      Log.d('Live journey watchdog fired; stopping GPS.');
      unawaited(stop());
    });

    await _saveSession(route, force: true);
  }

  void _subscribe(RouteContext route) {
    _subscription?.cancel();
    _subscription = ref
        .read(locationServiceProvider)
        .positionStream(
          notificationTitle: 'SeatWise journey in progress',
          notificationText: 'Tracking your trip to ${route.title}',
          batterySaver: state.batterySaver,
        )
        .listen(_onFix, onError: _onStreamError);
  }

  /// Switches between normal and battery-saver GPS while tracking.
  Future<void> setBatterySaver(bool value) async {
    state = state.copyWith(batterySaver: value);
    final route = state.route;
    if (state.status == LiveStatus.tracking && route != null) {
      _subscribe(route);
    }
  }

  Future<void> stop() async {
    final uid = ref.read(currentUserProvider)?.uid;
    await _teardown();
    if (uid != null) {
      await ref.read(journeySessionStoreProvider).clear(uid);
    }
    ref.read(notificationServiceProvider).cancelAll().ignore();
    state = LiveJourneyState(batterySaver: state.batterySaver);
  }

  void _onFix(TrackedFix fix) {
    final tracker = _tracker;
    if (tracker == null) return;
    _restartAttempts = 0;

    final progress = tracker.update(
      position: fix.coord,
      time: fix.time,
      speedMetersPerSecond: fix.speedMetersPerSecond,
    );

    if (progress.hasArrived) {
      state = state.copyWith(
        status: LiveStatus.arrived,
        progress: progress,
        gpsLost: false,
      );
      if (!_arrivedNotified) {
        _arrivedNotified = true;
        _notify(
          _arrivedId,
          'You have arrived',
          'Welcome to ${state.route?.title ?? 'your destination'}.',
        );
      }
      // Stop GPS (and the foreground-service notification) to save battery.
      unawaited(_finishAfterArrival());
      return;
    }

    state = state.copyWith(progress: progress, gpsLost: false);
    final route = state.route;
    if (route != null) unawaited(_saveSession(route, along: progress.distanceAlongMeters));

    if (!_soonNotified &&
        progress.fractionComplete > 0.1 &&
        progress.remainingDuration <=
            const Duration(minutes: AppConstants.arrivingSoonMinutes)) {
      _soonNotified = true;
      _notify(
        _soonId,
        'Arriving soon',
        'About ${Formatters.duration(progress.remainingDuration)} to go '
            '(estimate, not traffic-aware).',
      );
    }

    if (progress.isOffRoute && !_offRouteNotified) {
      _offRouteNotified = true;
      _notify(
        _offRouteId,
        'Off the planned route',
        'You appear to be ${Formatters.distanceKm(progress.offRouteMeters)} '
            'from the planned route.',
      );
    } else if (!progress.isOffRoute) {
      _offRouteNotified = false;
    }
  }

  /// The GPS stream failed. Retry a few times with a growing delay; only then
  /// show an error. The saved session stays, so the user can still resume.
  void _onStreamError(Object error) {
    Log.e('Location stream error', error: error);
    final route = state.route;
    if (state.status == LiveStatus.tracking &&
        route != null &&
        _restartAttempts < _maxRestartAttempts) {
      _restartAttempts++;
      final delay = Duration(seconds: 2 * _restartAttempts * _restartAttempts);
      _subscription?.cancel();
      _subscription = null;
      _retryTimer?.cancel();
      _retryTimer = Timer(delay, () {
        if (state.status == LiveStatus.tracking) _subscribe(route);
      });
      return;
    }
    state = state.copyWith(
      status: LiveStatus.error,
      message: 'GPS stopped unexpectedly. Check location settings, then use '
          '"Try again" to resume.',
    );
  }

  void _checkStale() {
    if (state.status != LiveStatus.tracking) return;
    final reference = state.progress?.fixTime ?? _startedAt;
    if (reference == null) return;
    final lost = DateTime.now().difference(reference) > AppConstants.gpsStaleAfter;
    if (lost != state.gpsLost) state = state.copyWith(gpsLost: lost);
  }

  // --- Session persistence (resume after interruption) -----------------------

  Future<void> _saveSession(
    RouteContext route, {
    double? along,
    bool force = false,
  }) async {
    final uid = ref.read(currentUserProvider)?.uid;
    if (uid == null) return;
    final now = DateTime.now();
    if (!force &&
        _lastSaved != null &&
        now.difference(_lastSaved!) < const Duration(seconds: 30)) {
      return;
    }
    _lastSaved = now;
    try {
      await ref.read(journeySessionStoreProvider).save(
            uid,
            JourneySession(
              title: route.title,
              originLat: route.origin.lat,
              originLng: route.origin.lng,
              destinationLat: route.destination.lat,
              destinationLng: route.destination.lng,
              departureMillis: route.departure.millisecondsSinceEpoch,
              durationSeconds: route.durationSeconds,
              distanceMeters: route.distanceMeters,
              recommendationJson: route.recommendation.toJson(),
              savedAtMillis: now.millisecondsSinceEpoch,
              lastAlongMeters: along ?? state.progress?.distanceAlongMeters ?? 0,
            ),
          );
    } catch (e) {
      Log.d('Could not save journey session: $e');
    }
  }

  /// The journey that was in progress when the app last closed, if any. Its
  /// polyline is not stored; the Live journey screen fetches the route again.
  RouteContext? pendingJourney() {
    final uid = ref.read(currentUserProvider)?.uid;
    if (uid == null || state.isActive) return null;
    final session = ref.read(journeySessionStoreProvider).load(uid);
    if (session == null) return null;
    try {
      final origin = GeoCoord(lat: session.originLat, lng: session.originLng);
      final destination =
          GeoCoord(lat: session.destinationLat, lng: session.destinationLng);
      return RouteContext(
        title: session.title,
        origin: origin,
        destination: destination,
        departure: DateTime.fromMillisecondsSinceEpoch(session.departureMillis),
        polyline: [origin, destination],
        distanceMeters: session.distanceMeters,
        durationSeconds: session.durationSeconds,
        recommendation: SeatRecommendation.fromJson(session.recommendationJson),
      );
    } catch (e) {
      Log.d('Saved journey could not be restored: $e');
      return null;
    }
  }

  /// Forgets a saved journey without resuming it.
  Future<void> discardPending() async {
    final uid = ref.read(currentUserProvider)?.uid;
    if (uid != null) await ref.read(journeySessionStoreProvider).clear(uid);
  }

  Future<void> _finishAfterArrival() async {
    final uid = ref.read(currentUserProvider)?.uid;
    await _stopStream();
    if (uid != null) await ref.read(journeySessionStoreProvider).clear(uid);
  }

  // --- Sharing ---------------------------------------------------------------

  /// Opens the SMS app with a progress snapshot for [contacts]. Returns false
  /// when no app could handle it.
  Future<bool> shareProgress(List<TrustedContact> contacts) {
    final text = shareText();
    return ref
        .read(launcherServiceProvider)
        .sendSms(contacts.map((c) => c.phone).toList(), text);
  }

  /// The message that would be sent (also used for "copy").
  String shareText() => JourneyShare.message(
        routeTitle: state.route?.title ?? 'my journey',
        progress: state.progress,
      );

  Future<void> _notify(int id, String title, String body) async {
    try {
      await ref.read(notificationServiceProvider).show(id: id, title: title, body: body);
    } catch (e) {
      Log.d('Notification failed: $e');
    }
  }

  Future<void> _stopStream() async {
    _staleTimer?.cancel();
    _staleTimer = null;
    _watchdog?.cancel();
    _watchdog = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    await _subscription?.cancel();
    _subscription = null;
  }

  Future<void> _teardown() async {
    await _stopStream();
    _tracker = null;
    _startedAt = null;
    _lastSaved = null;
  }
}

final liveJourneyControllerProvider =
    NotifierProvider<LiveJourneyController, LiveJourneyState>(
  LiveJourneyController.new,
);

/// A journey that was in progress when the app closed (or null). The home
/// screen offers to resume it.
final pendingJourneyProvider = Provider.autoDispose<RouteContext?>((ref) {
  // Re-evaluated when the live state changes (started, stopped, arrived).
  ref.watch(liveJourneyControllerProvider.select((s) => s.status));
  return ref.read(liveJourneyControllerProvider.notifier).pendingJourney();
});
