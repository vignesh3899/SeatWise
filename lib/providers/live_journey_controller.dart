import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../engine/journey_tracker.dart';
import '../models/live_journey.dart';
import '../models/route_context.dart';
import '../services/location_service.dart';
import '../utils/formatters.dart';
import '../utils/journey_share.dart';
import '../utils/logger.dart';
import 'feature_providers.dart';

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
  });

  final LiveStatus status;
  final RouteContext? route;
  final JourneyProgress? progress;
  final String? message;

  /// No GPS fix for [AppConstants.gpsStaleAfter].
  final bool gpsLost;
  final bool notificationsAllowed;

  bool get isActive =>
      status == LiveStatus.starting || status == LiveStatus.tracking;

  LiveJourneyState copyWith({
    LiveStatus? status,
    RouteContext? route,
    JourneyProgress? progress,
    String? message,
    bool? gpsLost,
    bool? notificationsAllowed,
  }) {
    return LiveJourneyState(
      status: status ?? this.status,
      route: route ?? this.route,
      progress: progress ?? this.progress,
      message: message ?? this.message,
      gpsLost: gpsLost ?? this.gpsLost,
      notificationsAllowed: notificationsAllowed ?? this.notificationsAllowed,
    );
  }
}

/// GPS journey tracking: progress along the route, ETA, arrival / off-route
/// notifications and a manual "send my progress" snapshot.
///
/// Positions are kept in memory only. Nothing is uploaded or stored; sharing is
/// an explicit, one-off SMS the user sends. The provider is NOT auto-disposed,
/// so tracking survives leaving the screen (Android keeps a foreground service
/// running with a visible notification until the user stops it).
class LiveJourneyController extends Notifier<LiveJourneyState> {
  StreamSubscription<TrackedFix>? _subscription;
  Timer? _staleTimer;
  JourneyTracker? _tracker;
  DateTime? _startedAt;

  bool _soonNotified = false;
  bool _arrivedNotified = false;
  bool _offRouteNotified = false;

  static const int _soonId = 101;
  static const int _arrivedId = 102;
  static const int _offRouteId = 103;

  @override
  LiveJourneyState build() {
    ref.onDispose(() {
      _subscription?.cancel();
      _staleTimer?.cancel();
    });
    return const LiveJourneyState();
  }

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

    state = LiveJourneyState(status: LiveStatus.starting, route: route);
    _soonNotified = false;
    _arrivedNotified = false;
    _offRouteNotified = false;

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
        );
        return;
      case LocationAccess.deniedForever:
        state = LiveJourneyState(
          status: LiveStatus.permissionBlocked,
          route: route,
          message: 'Location permission is blocked. Enable it in Settings.',
        );
        return;
      case LocationAccess.serviceDisabled:
        state = LiveJourneyState(
          status: LiveStatus.locationOff,
          route: route,
          message: 'Turn on location services to track your journey.',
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

    _subscription = location
        .positionStream(
          notificationTitle: 'SeatWise journey in progress',
          notificationText: 'Tracking your trip to ${route.title}',
        )
        .listen(_onFix, onError: _onStreamError);

    _staleTimer =
        Timer.periodic(const Duration(seconds: 15), (_) => _checkStale());
  }

  Future<void> stop() async {
    await _teardown();
    ref.read(notificationServiceProvider).cancelAll().ignore();
    state = const LiveJourneyState();
  }

  void _onFix(TrackedFix fix) {
    final tracker = _tracker;
    if (tracker == null) return;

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
      unawaited(_stopStream());
      return;
    }

    state = state.copyWith(progress: progress, gpsLost: false);

    if (!_soonNotified &&
        progress.fractionComplete > 0.1 &&
        progress.remainingDuration <=
            const Duration(minutes: AppConstants.arrivingSoonMinutes)) {
      _soonNotified = true;
      _notify(
        _soonId,
        'Arriving soon',
        'About ${Formatters.duration(progress.remainingDuration)} to go '
            '(estimate).',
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

  void _onStreamError(Object error) {
    Log.e('Location stream error', error: error);
    state = state.copyWith(
      status: LiveStatus.error,
      message:
          'GPS stopped unexpectedly. Check location settings and try again.',
    );
  }

  void _checkStale() {
    if (state.status != LiveStatus.tracking) return;
    final reference = state.progress?.fixTime ?? _startedAt;
    if (reference == null) return;
    final lost =
        DateTime.now().difference(reference) > AppConstants.gpsStaleAfter;
    if (lost != state.gpsLost) state = state.copyWith(gpsLost: lost);
  }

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
      await ref
          .read(notificationServiceProvider)
          .show(id: id, title: title, body: body);
    } catch (e) {
      Log.d('Notification failed: $e');
    }
  }

  Future<void> _stopStream() async {
    _staleTimer?.cancel();
    _staleTimer = null;
    await _subscription?.cancel();
    _subscription = null;
  }

  Future<void> _teardown() async {
    await _stopStream();
    _tracker = null;
    _startedAt = null;
  }
}

final liveJourneyControllerProvider =
    NotifierProvider<LiveJourneyController, LiveJourneyState>(
  LiveJourneyController.new,
);
