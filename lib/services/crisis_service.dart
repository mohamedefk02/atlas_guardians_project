import 'dart:async';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import '/models/crisis_model.dart';

class CrisisService {
  // This stream simulates data coming from a server
  Stream<CrisisData?> get crisisStream async* {
    // Simulate a delay before a crisis is detected
    await Future.delayed(const Duration(seconds: 3));
    
    yield CrisisData(
      redZoneCenter: Point(coordinates: Position(-6.8520, 33.9730)),
      radius: 800.0,
      crisisType: "Flood Warning",
    );
  }
}