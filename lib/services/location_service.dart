import 'package:geolocator/geolocator.dart';

import '../models/geo_coord.dart';

enum LocationAccess { granted, denied, deniedForever, serviceDisabled }

/// One GPS reading.
class TrackedFix {
  const TrackedFix({
    required this.coord,
    required this.time,
    this.speedMetersPerSecond,
    this.accuracyMeters,
  });

  final GeoCoord coord;
  final DateTime time;
  final double? speedMetersPerSecond;
  final double? accuracyMeters;
}

/// Wraps the `geolocator` plugin so the rest of the app never touches it.
///
/// While a stream is active Android runs a foreground service with an ongoing
/// notification, so tracking keeps working with the screen off. Nothing is
/// recorded or uploaded; positions live only in memory.
class LocationService {
  Future<LocationAccess> ensureAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return switch (permission) {
      LocationPermission.whileInUse ||
      LocationPermission.always =>
        LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  /// One-off position fix, or null when unavailable.
  Future<GeoCoord?> currentCoord() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return GeoCoord(lat: p.latitude, lng: p.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  /// Position updates while moving; see [batterySaver] for the trade-off.
  Stream<TrackedFix> positionStream({
    required String notificationTitle,
    required String notificationText,
    bool batterySaver = false,
  }) {
    // Normal: precise fixes about every 8 s / 30 m. Battery saver: coarser,
    // network-assisted fixes about every 15 s / 100 m, still plenty for a bus
    // moving along a known route.
    final settings = AndroidSettings(
      accuracy: batterySaver ? LocationAccuracy.medium : LocationAccuracy.high,
      distanceFilter: batterySaver ? 100 : 30,
      intervalDuration: Duration(seconds: batterySaver ? 15 : 8),
      foregroundNotificationConfig: ForegroundNotificationConfig(
        notificationTitle: notificationTitle,
        notificationText: notificationText,
        // The app's launcher icon is named "launcher_icon" (see AndroidManifest).
        notificationIcon: const AndroidResource(
          name: 'launcher_icon',
          defType: 'mipmap',
        ),
        enableWakeLock: true,
        setOngoing: true,
      ),
    );

    return Geolocator.getPositionStream(locationSettings: settings).map(
      (p) => TrackedFix(
        coord: GeoCoord(lat: p.latitude, lng: p.longitude),
        time: DateTime.now(),
        speedMetersPerSecond: p.speed >= 0 ? p.speed : null,
        accuracyMeters: p.accuracy,
      ),
    );
  }
}
