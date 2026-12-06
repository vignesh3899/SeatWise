import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../core/constants.dart';
import '../../models/attraction.dart';
import '../../models/geo_coord.dart';
import '../../widgets/route_map.dart';

/// Renders the route polyline over OpenStreetMap tiles with the origin,
/// destination and scenic attractions (colour-coded by side) as markers.
class MapScreen extends StatelessWidget {
  const MapScreen({
    super.key,
    required this.polyline,
    required this.attractions,
    required this.side,
    required this.origin,
    required this.destination,
  });

  final List<GeoCoord> polyline;
  final List<Attraction> attractions;
  final SeatSide side;
  final GeoCoord origin;
  final GeoCoord destination;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Route map')),
      body: RouteMap(
        polyline: polyline,
        fitTo: polyline.length >= 2 ? polyline : [origin, destination],
        routeColor: AppTheme.sideColor(side),
        markers: [
          RouteMap.pin(origin, Icons.trip_origin, Colors.green),
          RouteMap.pin(destination, Icons.location_on, Colors.red),
          for (final a in attractions.take(40))
            RouteMap.pin(
              a.location,
              Icons.circle,
              AppTheme.sideColor(a.side),
              size: 14,
            ),
        ],
      ),
      bottomNavigationBar: _Legend(side: side),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.side});

  final SeatSide side;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          children: [
            _item(AppTheme.leftColor, 'Left-side sights'),
            _item(AppTheme.rightColor, 'Right-side sights'),
            _item(AppTheme.sideColor(side), 'Recommended: ${side.label}'),
          ],
        ),
      ),
    );
  }

  Widget _item(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 6),
          Text(label),
        ],
      );
}
