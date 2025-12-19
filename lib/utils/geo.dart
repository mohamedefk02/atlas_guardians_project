import 'dart:math';

List<List<double>> generateCirclePolygon(
  double lat,
  double lng,
  double radiusMeters,
) {
  const earthRadius = 6378137.0;
  final List<List<double>> points = [];

  for (int i = 0; i <= 60; i++) {
    final angle = i * 6 * pi / 180;
    final dx = radiusMeters * cos(angle);
    final dy = radiusMeters * sin(angle);

    final newLat = lat + (dy / earthRadius) * (180 / pi);
    final newLng =
        lng + (dx / earthRadius) * (180 / pi) / cos(lat * pi / 180);

    points.add([newLng, newLat]);
  }

  return points;
}
