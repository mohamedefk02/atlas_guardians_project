import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

class CrisisData {
  final Point redZoneCenter;
  final double radius;
  final String crisisType;

  CrisisData({
    required this.redZoneCenter,
    required this.radius,
    required this.crisisType,
  });

  /// Allows creating a modified copy of this CrisisData
  CrisisData copyWith({
    Point? redZoneCenter,
    double? radius,
    String? crisisType,
  }) {
    return CrisisData(
      redZoneCenter: redZoneCenter ?? this.redZoneCenter,
      radius: radius ?? this.radius,
      crisisType: crisisType ?? this.crisisType,
    );
  }
}
