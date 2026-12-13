import 'dart:math' as math;

import '../models/geo_coord.dart';
import 'constants.dart';
import 'geo.dart';

/// Where a point falls relative to a polyline.
class PolylineHit {
  const PolylineHit({
    required this.segmentIndex,
    required this.alongMeters,
    required this.offMeters,
    required this.point,
  });

  /// Index of the polyline segment (`pts[i]` -> `pts[i+1]`) that is closest.
  final int segmentIndex;

  /// Distance from the start of the polyline to the projected point.
  final double alongMeters;

  /// Distance from the query point to the polyline.
  final double offMeters;

  /// The projected (closest) point on the polyline.
  final GeoCoord point;
}

/// Where a point falls relative to one route segment (planar approximation).
class SegmentProjection {
  const SegmentProjection({required this.distanceMeters, required this.cross});

  /// Distance from the point to the closest point ON the segment (not the
  /// infinite line through it).
  final double distanceMeters;

  /// Cross product of the segment direction and the vector to the point.
  /// Positive = the point is to the LEFT of the direction of travel,
  /// negative = RIGHT, zero = on the line.
  final double cross;
}

/// Pure polyline geometry used by the corridor queries, live-journey tracker
/// and route analysis. Everything works at route scale (planar approximation
/// per segment), which is accurate to well under a metre per kilometre.
class RouteMath {
  RouteMath._();

  static const double _metersPerDegLat = 110540.0;
  static const double _metersPerDegLng = 111320.0;

  /// Cumulative distance (metres) at each vertex. `result[0]` is 0.
  static List<double> cumulativeDistances(List<GeoCoord> pts) {
    final cum = List<double>.filled(pts.length, 0);
    for (var i = 1; i < pts.length; i++) {
      cum[i] = cum[i - 1] + Geo.distanceMeters(pts[i - 1], pts[i]);
    }
    return cum;
  }

  static double length(List<GeoCoord> pts) =>
      pts.length < 2 ? 0 : cumulativeDistances(pts).last;

  /// Projects [p] onto the polyline, searching segments `[start, end)`.
  /// [cum] must be `cumulativeDistances(pts)`.
  static PolylineHit project(
    List<GeoCoord> pts,
    List<double> cum,
    GeoCoord p, {
    int start = 0,
    int? end,
  }) {
    assert(pts.isNotEmpty, 'polyline must not be empty');
    if (pts.length == 1) {
      return PolylineHit(
        segmentIndex: 0,
        alongMeters: 0,
        offMeters: Geo.distanceMeters(p, pts.first),
        point: pts.first,
      );
    }

    final lastSegment = pts.length - 1; // exclusive upper bound
    final from = start.clamp(0, lastSegment - 1);
    final to = (end ?? lastSegment).clamp(from + 1, lastSegment);
    final cosLat = math.cos(p.lat * math.pi / 180.0);

    var bestIndex = from;
    var bestT = 0.0;
    var bestDist2 = double.infinity;

    for (var i = from; i < to; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      // Coordinates relative to p, in degrees (lng scaled by cos(lat)).
      final ax = (a.lng - p.lng) * cosLat;
      final ay = a.lat - p.lat;
      final dx = (b.lng - a.lng) * cosLat;
      final dy = b.lat - a.lat;
      final len2 = dx * dx + dy * dy;
      var t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy)) / len2;
      t = t.clamp(0.0, 1.0);
      final px = ax + t * dx;
      final py = ay + t * dy;
      final d2 = px * px + py * py;
      if (d2 < bestDist2) {
        bestDist2 = d2;
        bestIndex = i;
        bestT = t;
      }
    }

    final a = pts[bestIndex];
    final b = pts[bestIndex + 1];
    final projected = GeoCoord(
      lat: a.lat + (b.lat - a.lat) * bestT,
      lng: a.lng + (b.lng - a.lng) * bestT,
    );
    final segLen = cum[bestIndex + 1] - cum[bestIndex];
    return PolylineHit(
      segmentIndex: bestIndex,
      alongMeters: cum[bestIndex] + segLen * bestT,
      offMeters: Geo.distanceMeters(p, projected),
      point: projected,
    );
  }

  /// Distance from [p] to the segment `a`-`b` plus which side of it [p] is on.
  /// Unlike a great-circle cross-track distance this never measures to the
  /// extension of the segment, so a point far ahead of the segment is far away.
  static SegmentProjection projectOnSegment(GeoCoord p, GeoCoord a, GeoCoord b) {
    final cosLat = math.cos(a.lat * math.pi / 180.0);
    final px = (p.lng - a.lng) * cosLat * _metersPerDegLng;
    final py = (p.lat - a.lat) * _metersPerDegLat;
    final bx = (b.lng - a.lng) * cosLat * _metersPerDegLng;
    final by = (b.lat - a.lat) * _metersPerDegLat;
    final len2 = bx * bx + by * by;
    final t = len2 == 0 ? 0.0 : ((px * bx + py * by) / len2).clamp(0.0, 1.0);
    final dx = px - bx * t;
    final dy = py - by * t;
    return SegmentProjection(
      distanceMeters: math.sqrt(dx * dx + dy * dy),
      cross: bx * py - by * px,
    );
  }

  /// Distance in metres from [p] to the segment `a`-`b`.
  static double pointToSegmentMeters(GeoCoord p, GeoCoord a, GeoCoord b) {
    final cosLat = math.cos(a.lat * math.pi / 180.0);
    final px = (p.lng - a.lng) * cosLat * _metersPerDegLng;
    final py = (p.lat - a.lat) * _metersPerDegLat;
    final bx = (b.lng - a.lng) * cosLat * _metersPerDegLng;
    final by = (b.lat - a.lat) * _metersPerDegLat;
    final len2 = bx * bx + by * by;
    if (len2 == 0) return math.sqrt(px * px + py * py);
    final t = ((px * bx + py * by) / len2).clamp(0.0, 1.0);
    final dx = px - bx * t;
    final dy = py - by * t;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Douglas-Peucker simplification (iterative, so long routes cannot overflow
  /// the stack). The first and last vertices are always kept.
  static List<GeoCoord> simplify(List<GeoCoord> pts, double toleranceMeters) {
    final n = pts.length;
    if (n <= 2) return List<GeoCoord>.of(pts);

    final keep = List<bool>.filled(n, false);
    keep[0] = true;
    keep[n - 1] = true;
    final stack = <(int, int)>[(0, n - 1)];

    while (stack.isNotEmpty) {
      final (s, e) = stack.removeLast();
      var maxDist = 0.0;
      var index = -1;
      for (var i = s + 1; i < e; i++) {
        final d = pointToSegmentMeters(pts[i], pts[s], pts[e]);
        if (d > maxDist) {
          maxDist = d;
          index = i;
        }
      }
      if (index != -1 && maxDist > toleranceMeters) {
        keep[index] = true;
        stack.add((s, index));
        stack.add((index, e));
      }
    }

    return [
      for (var i = 0; i < n; i++)
        if (keep[i]) pts[i],
    ];
  }

  /// Simplifies until at most [maxVertices] remain, widening the tolerance
  /// as needed. Never returns fewer than two vertices (when given two+).
  static List<GeoCoord> simplifyToMax(List<GeoCoord> pts, int maxVertices) {
    var result = pts;
    var tolerance = 25.0;
    var guard = 0;
    while (result.length > maxVertices && guard < 40) {
      result = simplify(result, tolerance);
      tolerance *= 1.6;
      guard++;
    }
    return result;
  }

  /// Point at [distanceMeters] along the polyline (clamped to its ends).
  static GeoCoord pointAtDistance(
    List<GeoCoord> pts,
    List<double> cum,
    double distanceMeters,
  ) {
    if (pts.length == 1 || distanceMeters <= 0) return pts.first;
    if (distanceMeters >= cum.last) return pts.last;

    var lo = 0;
    var hi = cum.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) >> 1;
      if (cum[mid] <= distanceMeters) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final segLen = cum[hi] - cum[lo];
    final t = segLen == 0 ? 0.0 : (distanceMeters - cum[lo]) / segLen;
    return Geo.lerp(pts[lo], pts[hi], t);
  }

  /// Evenly spaced points along the route, including both ends. Produces at
  /// least two points for any route with positive length.
  static List<GeoCoord> resample(List<GeoCoord> pts, double spacingMeters) {
    if (pts.length < 2) return List<GeoCoord>.of(pts);
    final cum = cumulativeDistances(pts);
    final total = cum.last;
    if (total <= 0) return [pts.first, pts.last];

    final steps = math.max(1, (total / spacingMeters).ceil());
    return [
      for (var i = 0; i <= steps; i++)
        pointAtDistance(pts, cum, total * i / steps),
    ];
  }

  /// Coarse grid cell (0.1 degree, roughly 11 km) used to bucket community
  /// reports so Firestore can query a route with `whereIn` instead of a
  /// 2-D range query, which Firestore does not support.
  static String cellId(GeoCoord c) =>
      '${(c.lat * 10).floor()}_${(c.lng * 10).floor()}';

  /// Every grid cell the polyline passes through (sampled every ~500 m).
  static Set<String> cellsAlong(List<GeoCoord> pts) {
    final cells = <String>{};
    if (pts.isEmpty) return cells;
    cells.add(cellId(pts.first));
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1];
      final b = pts[i];
      final steps = math.max(1, (Geo.distanceMeters(a, b) / 500).ceil());
      for (var s = 1; s <= steps; s++) {
        cells.add(cellId(Geo.lerp(a, b, s / steps)));
      }
    }
    return cells;
  }
}

/// A point's position relative to a [RouteCorridor].
class CorridorHit {
  const CorridorHit({required this.offMeters, required this.alongMeters});

  final double offMeters;
  final double alongMeters;
}

/// A route prepared for corridor queries: the full polyline plus a simplified
/// copy that keeps Overpass `around:` requests small and POI projection fast.
class RouteCorridor {
  RouteCorridor._({
    required this.full,
    required this.fullLengthMeters,
    required this.simplified,
    required List<double> simplifiedCum,
    required double scale,
  })  : _simplifiedCum = simplifiedCum,
        _scale = scale;

  factory RouteCorridor.fromPolyline(
    List<GeoCoord> polyline, {
    int maxVertices = AppConstants.corridorMaxVertices,
  }) {
    final fullLength = RouteMath.length(polyline);
    final simplified = RouteMath.simplifyToMax(polyline, maxVertices);
    final simplifiedCum = RouteMath.cumulativeDistances(simplified);
    final simplifiedLength = simplifiedCum.isEmpty ? 0.0 : simplifiedCum.last;
    return RouteCorridor._(
      full: polyline,
      fullLengthMeters: fullLength,
      simplified: simplified,
      simplifiedCum: simplifiedCum,
      // The simplified line is slightly shorter; rescale so "distance along"
      // values line up with the real route length.
      scale: simplifiedLength > 0 ? fullLength / simplifiedLength : 1.0,
    );
  }

  final List<GeoCoord> full;
  final double fullLengthMeters;
  final List<GeoCoord> simplified;
  final List<double> _simplifiedCum;
  final double _scale;

  bool get isUsable => simplified.length >= 2 && fullLengthMeters > 0;

  CorridorHit locate(GeoCoord p) {
    final hit = RouteMath.project(simplified, _simplifiedCum, p);
    return CorridorHit(
      offMeters: hit.offMeters,
      alongMeters: hit.alongMeters * _scale,
    );
  }

  /// Overpass filter fragment: `around:<radius>,lat,lon,lat,lon,...`.
  String overpassAround(double radiusMeters) {
    final coords = simplified
        .map((c) => '${c.lat.toStringAsFixed(5)},${c.lng.toStringAsFixed(5)}')
        .join(',');
    return 'around:${radiusMeters.round()},$coords';
  }

  Set<String> reportCells() => RouteMath.cellsAlong(full);
}
