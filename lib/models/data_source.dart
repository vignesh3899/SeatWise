/// How trustworthy / fresh a piece of information is. Every Phase 2 screen
/// shows one of these next to its data so the user can tell a real-time reading
/// from a community report or a calculated estimate.
enum DataKind {
  /// Measured on this device right now (e.g. GPS position).
  live,

  /// Submitted by other SeatWise users; may be stale or wrong.
  communityReport,

  /// Taken from a map/database that is not real-time (OpenStreetMap,
  /// OpenCelliD). Can be outdated or incomplete.
  mapData,

  /// Calculated by SeatWise from rules of thumb, not measured.
  estimate;

  String get label => switch (this) {
        DataKind.live => 'Live',
        DataKind.communityReport => 'Community report',
        DataKind.mapData => 'Map data · not real-time',
        DataKind.estimate => 'Estimate',
      };
}

/// Where a piece of data came from.
enum DataSource {
  openStreetMap(DataKind.mapData, 'OpenStreetMap'),
  communityReports(DataKind.communityReport, 'SeatWise community'),
  openCellId(DataKind.mapData, 'OpenCelliD'),
  deviceGps(DataKind.live, 'Device GPS'),
  routeGeometry(DataKind.estimate, 'Route geometry'),
  heuristic(DataKind.estimate, 'SeatWise estimate');

  const DataSource(this.kind, this.label);

  final DataKind kind;
  final String label;
}
