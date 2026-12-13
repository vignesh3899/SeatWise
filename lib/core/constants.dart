/// Application-wide constants: API endpoints, Firestore collection names and
/// the tunable weights that drive the recommendation engine.
class AppConstants {
  AppConstants._();

  static const String appName = 'SeatWise';

  // --- Firestore collections -------------------------------------------------
  static const String usersCollection = 'users';
  static const String journeysCollection = 'journeys';
  static const String feedbackCollection = 'feedback';

  /// Most recent journeys loaded into History (each one carries the full
  /// recommendation, so an unbounded stream gets heavy).
  static const int journeyHistoryLimit = 50;

  /// Community-submitted road/safety reports (Phase 2). See firestore.rules.
  static const String routeReportsCollection = 'route_reports';

  /// Community-submitted bus-stop crowd reports (Phase 2). See firestore.rules.
  static const String stopCrowdReportsCollection = 'stop_crowd_reports';

  // --- Cloud Function --------------------------------------------------------
  static const String recommendFunction = 'recommendSeat';

  // --- Free API base URLs ----------------------------------------------------
  static const String orsBaseUrl = 'https://api.heigit.org/openrouteservice';
  static const String openWeatherBaseUrl =
      'https://api.openweathermap.org/data/2.5';
  static const String nominatimBaseUrl =
      'https://nominatim.openstreetmap.org';
  static const String overpassBaseUrl =
      'https://overpass-api.de/api/interpreter';

  /// Public Overpass mirror used only when the primary endpoint fails.
  static const String overpassFallbackUrl =
      'https://overpass.kumi.systems/api/interpreter';

  /// OpenCelliD (crowd-sourced cell-tower database; free API key required).
  static const String openCellIdBaseUrl = 'https://opencellid.org';

  /// Nominatim and Overpass require a descriptive User-Agent / Referer.
  static const String httpUserAgent =
      'SeatWise/1.0 (https://github.com/vignesh3899/SeatWise)';

  /// Must match `applicationId` in android/app/build.gradle.kts. Used as the
  /// flutter_map `userAgentPackageName` as required by the OSM tile policy.
  static const String androidPackageName = 'com.example.seatwise';

  // --- Engine tuning ---------------------------------------------------------

  /// How far (metres) off the route an OSM attraction may be to still count.
  static const double attractionSearchRadiusMeters = 1500;

  /// Maximum number of attractions to keep per side for scenic scoring.
  static const int maxAttractionsPerSide = 25;

  /// Segment sampling: target distance between analysed points (metres).
  static const double segmentSampleMeters = 2000;

  /// Weights used to combine the per-side sub-scores into a final score.
  /// They must sum to 1.0.
  static const double weightComfort = 0.45; // shade / sun avoidance
  static const double weightScenic = 0.35; // attractions + view
  static const double weightWeather = 0.20; // weather-driven comfort

  /// Attractions closer than this to the route centre line have no clear side.
  static const double sideAmbiguityMeters = 30.0;

  /// Minimum score gap (0..100) below which the two sides are called a tie.
  static const double tieThreshold = 4.0;

  // --- Phase 2: route corridor queries --------------------------------------

  /// Max vertices sent to Overpass `around:` filters (keeps requests small).
  static const int corridorMaxVertices = 120;

  /// Default search radius (metres) for hospitals, police and 24/7 facilities.
  static const double emergencyRadiusMeters = 3000;

  /// A bus stop counts as "on the route" within this distance (metres).
  static const double busStopCorridorMeters = 150;

  /// Road closures / construction count as "on the route" within this distance.
  static const double alertCorridorMeters = 200;

  /// Overpass responses are cached this long (map data changes slowly).
  static const Duration overpassCacheTtl = Duration(minutes: 30);

  /// Weather responses are cached this long.
  static const Duration weatherCacheTtl = Duration(minutes: 10);

  /// Community-report reads are reused this long.
  static const Duration reportReadCacheTtl = Duration(seconds: 60);

  /// Planned routes are cached this long (same trip = no new routing call).
  static const Duration routeCacheTtl = Duration(minutes: 15);

  /// Forecast responses are cached this long.
  static const Duration forecastCacheTtl = Duration(minutes: 30);

  /// Cell-tower counts are cached this long (database changes slowly).
  static const Duration coverageCacheTtl = Duration(hours: 24);

  // --- Phase 2: community reports --------------------------------------------

  /// Crowd reports older than this are ignored.
  static const Duration crowdReportWindow = Duration(minutes: 90);

  /// Crowd reports lose half their weight every this many minutes.
  static const double crowdHalfLifeMinutes = 25;

  /// A traveller may only report a stop's crowd when this close to it.
  static const double reportMaxStopDistanceMeters = 300;

  /// A traveller may only report a road issue when this close to the route.
  static const double reportMaxRouteDistanceMeters = 3000;

  /// Independent travellers needed before a stop shows a crowd level.
  static const int crowdMinIndependentReports = 2;

  /// A community report flagged by this many people is hidden.
  static const int reportHideFlagCount = 3;

  /// Road/safety reports older than this are hidden.
  static const Duration alertReportWindow = Duration(hours: 6);

  // --- Phase 2: live journey -------------------------------------------------

  /// The traveller counts as arrived within this distance of the destination.
  static const double arrivalRadiusMeters = 300;

  /// Default "arriving soon" notification lead time.
  static const int arrivingSoonMinutes = 10;

  /// More than this far from the planned route counts as off-route.
  static const double offRouteMeters = 300;

  /// GPS fixes older than this are treated as a lost signal.
  static const Duration gpsStaleAfter = Duration(seconds: 60);

  /// Maximum trusted contacts stored on the device.
  static const int maxTrustedContacts = 5;

  // --- Phase 2: coverage estimate --------------------------------------------

  /// Number of points along the route sampled for tower density.
  static const int coverageSamplePoints = 8;

  /// Half-side (degrees) of the box searched around each sample (~5.5 km).
  static const double coverageBoxHalfSideDegrees = 0.008;
}

/// Which side of the vehicle a seat is on.
enum SeatSide {
  left,
  right,
  either;

  String get label => switch (this) {
        SeatSide.left => 'Left',
        SeatSide.right => 'Right',
        SeatSide.either => 'Either side',
      };
}
