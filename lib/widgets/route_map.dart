import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../core/constants.dart';
import '../models/geo_coord.dart';

/// OpenStreetMap view of a route with optional markers. Shared by the route map
/// screen and the live journey screen so the map setup lives in one place.
class RouteMap extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final points = polyline.map(toLatLng).toList();
    final hasLine = points.length >= 2;
    final framed = (fitTo ?? polyline).map(toLatLng).toList();

    return FlutterMap(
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
          attributions: [TextSourceAttribution('© OpenStreetMap contributors')],
        ),
      ],
    );
  }
}
