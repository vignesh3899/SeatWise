import 'package:equatable/equatable.dart';

import 'geo_coord.dart';

enum FacilityType {
  hospital('Hospital'),
  police('Police'),
  pharmacy('Pharmacy'),
  clinic('Clinic'),
  fuel('Fuel station'),
  foodAndDrink('Food & drink');

  const FacilityType(this.label);
  final String label;
}

/// A hospital, police station or 24/7 facility near the route (OpenStreetMap).
class EmergencyFacility extends Equatable {
  const EmergencyFacility({
    required this.id,
    required this.name,
    required this.type,
    required this.location,
    required this.distanceFromRouteMeters,
    required this.distanceAlongRouteMeters,
    this.phone,
    this.openingHours,
    this.is24h = false,
    this.hasEmergencyDepartment,
    this.address,
  });

  /// OSM element id, e.g. `n12345` / `w678`.
  final String id;
  final String name;
  final FacilityType type;
  final GeoCoord location;

  /// Straight-line distance to the nearest point of the route.
  final double distanceFromRouteMeters;

  /// How far along the route (from the start) the nearest point is.
  final double distanceAlongRouteMeters;

  /// Phone number exactly as tagged in OpenStreetMap; null when not mapped.
  final String? phone;
  final String? openingHours;
  final bool is24h;

  /// OSM `emergency=yes`; null when the tag is absent (unknown, not "no").
  final bool? hasEmergencyDepartment;
  final String? address;

  @override
  List<Object?> get props => [id, name, type, location];
}
