import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../core/constants.dart';
import '../core/route_math.dart';
import '../models/geo_coord.dart';

/// OpenStreetMap view of a route with optional markers. Shared by the route map
/// screen and the live journey screen so the map setup lives in one place.
///
/// Rendering cost is kept low: the drawn line is simplified to a few hundred
/// points (a long route has tens of thousands, far more than a phone screen
/// can show), and tile buffering is reduced.
class RouteMap extends StatefulWidget {
  const RouteMap({
    super.key,
    required this.polyline,
    this.routeColor = Colors.teal,
    this.markers = const [],
    this.fitTo,
    this.padding = const EdgeInsets.all(48),
  });

  final List<GeoCoord> polyline;

  /// Points the initial camera should frame. Defaults to [polyline]; lets a
  /// caller with no drawn route (only end points) still centre the map.
  final List<GeoCoord>? fitTo;
  final Color routeColor;
  final List<Marker> markers;
  final EdgeInsets padding;

  /// Most vertices ever drawn for the route line.
  static const int maxDrawnVertices = 600;

  static ll.LatLng toLatLng(GeoCoord c) => ll.LatLng(c.lat, c.lng);

  /// A simple icon marker.
  static Marker pin(
    GeoCoord c,
    IconData icon,
    Color color, {
    double size = 30,
  }) {
    return Marker(
      point: toLatLng(c),
      width: size + 8,
      height: size + 8,
      child: Icon(icon, color: color, size: size),
    );
  }

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  late List<ll.LatLng> _drawn = _simplify(widget.polyline);

  static List<ll.LatLng> _simplify(List<GeoCoord> polyline) {
    final reduced = polyline.length > RouteMap.maxDrawnVertices
        ? RouteMath.simplifyToMax(polyline, RouteMap.maxDrawnVertices)
        : polyline;
    return reduced.map(RouteMap.toLatLng).toList();
  }

  @override
  void didUpdateWidget(RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only redo the (comparatively costly) simplification for a new route.
    if (!identical(oldWidget.polyline, widget.polyline)) {
      _drawn = _simplify(widget.polyline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = _drawn;
    final hasLine = points.length >= 2;
    final framed =
        (widget.fitTo ?? widget.polyline).map(RouteMap.toLatLng).toList();
    final padding = widget.padding;
    final routeColor = widget.routeColor;
    final markers = widget.markers;

    return RepaintBoundary(
      child: FlutterMap(
        options: MapOptions(
          initialCameraFit: framed.length >= 2
              ? CameraFit.bounds(
                  bounds: LatLngBounds.fromPoints(framed),
                  padding: padding,
                )
              : null,
          initialCenter:
              framed.isNotEmpty ? framed.first : const ll.LatLng(20, 78),
          initialZoom: framed.isNotEmpty ? 13 : 4,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: AppConstants.androidPackageName,
            // Keep fewer off-screen tiles in memory and fetch fewer around the
            // edge: less memory and less data on a phone.
            keepBuffer: 1,
            panBuffer: 1,
          ),
          if (hasLine)
            PolylineLayer(
              polylines: [
                Polyline(
                  points: points,
                  strokeWidth: 5,
                  color: routeColor.withValues(alpha: 0.85),
                ),
              ],
            ),
          MarkerLayer(markers: markers),
          const RichAttributionWidget(
            attributions: [
              TextSourceAttribution('© OpenStreetMap contributors'),
            ],
          ),
        ],
      ),
    );
  }
}
