import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

/// ---------------- MODELS ----------------
class CrisisData {
  final String crisisType;
  final Point redZoneCenter;
  final double radius;

  CrisisData({
    required this.crisisType,
    required this.redZoneCenter,
    required this.radius,
  });
}

enum DangerState { safe, near, inside }

/// ---------------- SCREEN ----------------
class RealCrisisMapScreen extends StatefulWidget {
  final String accessToken;
  const RealCrisisMapScreen({super.key, required this.accessToken});

  @override
  State<RealCrisisMapScreen> createState() => _RealCrisisMapScreenState();
}

class _RealCrisisMapScreenState extends State<RealCrisisMapScreen> {
  MapboxMap? _map;
  PolygonAnnotationManager? _polygonManager;
  PolylineAnnotationManager? _polylineManager;
  PointAnnotationManager? _pointManager;

  CrisisData? _crisis;

  /// SIMULATED USER POSITION
  Point _userLocation = Point(
    coordinates: Position(-6.8498, 33.9716),
  );

  final Point _safeHub = Point(
    coordinates: Position(-6.835, 33.985),
  );

  Timer? _moveTimer;
  bool _isEvacuating = false;
  bool _loadingRoute = false;
  bool _showRecenter = false;

  List<Position> _route = [];
  int _routeIndex = 0;

  String _instruction = "TRACKING USER";

  @override
  void initState() {
    super.initState();
    _crisis = CrisisData(
      crisisType: "Flood",
      redZoneCenter: Point(
        coordinates: Position(-6.8498, 33.9716),
      ),
      radius: 400,
    );
  }

  @override
  void dispose() {
    _moveTimer?.cancel();
    super.dispose();
  }

  /// ---------------- MAP ----------------
  void _onMapCreated(MapboxMap map) async {
    _map = map;

    _polygonManager =
        await map.annotations.createPolygonAnnotationManager();
    _polylineManager =
        await map.annotations.createPolylineAnnotationManager();
    _pointManager =
        await map.annotations.createPointAnnotationManager();

    /// USER LOCATION PUCK (REAL USER)
    await _map!.location.updateSettings(
      LocationComponentSettings(
        enabled: true,
        pulsingEnabled: true,
        pulsingColor: Colors.blue.toARGB32(),
        locationPuck: LocationPuck(
          locationPuck2D: LocationPuck2D(
            bearingImage: null,
            shadowImage: null,
          ),
        ),
      ),
    );

    /// SAFE HUB MARKER
    await _pointManager!.create(
      PointAnnotationOptions(
        geometry: _safeHub,
        iconImage: "home-15",
        iconSize: 2.5,
        textField: "SAFE HUB",
        textOffset: [0, 2],
        textColor: Colors.green.toARGB32(),
      ),
    );

    _syncUserMarker();
    _drawMap();
  }

  /// ---------------- GEO ----------------
  double _distance(Point a, Point b) {
    const R = 6371000;
    final lat1 = a.coordinates.lat * math.pi / 180;
    final lat2 = b.coordinates.lat * math.pi / 180;
    final dLat = lat2 - lat1;
    final dLng =
        (b.coordinates.lng - a.coordinates.lng) * math.pi / 180;

    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);

    return 2 * R * math.asin(math.sqrt(h));
  }

  DangerState _dangerState() {
    final d = _distance(_userLocation, _crisis!.redZoneCenter);
    if (d <= _crisis!.radius) return DangerState.inside;
    if (d <= _crisis!.radius + 200) return DangerState.near;
    return DangerState.safe;
  }

  /// ---------------- SIMULATION ----------------
  void _teleport(Point p) {
    setState(() => _userLocation = p);
    _map?.setCamera(CameraOptions(center: p));
    _syncUserMarker();
    _drawMap();
  }

  void _nudge(double dLng, double dLat) {
    if (_isEvacuating) return;
    _teleport(
      Point(
        coordinates: Position(
          _userLocation.coordinates.lng + dLng,
          _userLocation.coordinates.lat + dLat,
        ),
      ),
    );
  }

  /// ---------------- EVACUATION ----------------
  Future<void> _startEvacuation() async {
    setState(() => _loadingRoute = true);
    await _fetchRoute();
    setState(() {
      _loadingRoute = false;
      _isEvacuating = true;
      _instruction = "EVACUATING";
    });
    _simulateMovement();
  }

  Future<void> _fetchRoute() async {
    final s = _userLocation.coordinates;
    final e = _safeHub.coordinates;

    final url =
        "https://api.mapbox.com/directions/v5/mapbox/walking/"
        "${s.lng},${s.lat};${e.lng},${e.lat}"
        "?geometries=geojson&access_token=${widget.accessToken}";

    final res = await http.get(Uri.parse(url));
    final data = json.decode(res.body);

    _route = data['routes'][0]['geometry']['coordinates']
        .map<Position>(
          (c) => Position(c[0].toDouble(), c[1].toDouble()),
        )
        .toList();
  }

  void _simulateMovement() {
    _routeIndex = 0;
    _moveTimer?.cancel();

    _moveTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (_routeIndex >= _route.length - 1) {
        _stopEvacuation("Arrived at Hub");
        return;
      }

      _routeIndex++;
      _userLocation = Point(coordinates: _route[_routeIndex]);
      _syncUserMarker();

      // توقف مباشرة إذا خرج المستخدم من danger zone
      if (_dangerState() == DangerState.safe) {
        _stopEvacuation("You are now SAFE");
        return;
      }

      if (!_showRecenter) {
        _map?.setCamera(CameraOptions(center: _userLocation));
      }
    });
  }

  void _stopEvacuation(String message) {
    _moveTimer?.cancel();
    setState(() {
      _isEvacuating = false;
      _instruction = message;
    });
  }

  /// ---------------- SYNC USER MARKER ----------------
  void _syncUserMarker() async {
    if (_pointManager == null) return;

    await _pointManager!.deleteAll();

    await _pointManager!.create(
      PointAnnotationOptions(
        geometry: _userLocation,
        iconImage: "marker-15",
        iconSize: 2.5,
        textField: "YOU",
        textOffset: [0, 2],
        textColor: Colors.blue.toARGB32(),
      ),
    );

    _drawMap();
  }

  /// ---------------- DRAW ----------------
  void _drawMap() async {
    if (_polygonManager == null) return;

    await _polygonManager!.deleteAll();
    await _polylineManager?.deleteAll();

    await _polygonManager!.create(
      PolygonAnnotationOptions(
        geometry: Polygon(
          coordinates: [
            _circle(
              _crisis!.redZoneCenter,
              _crisis!.radius,
            )
          ],
        ),
        fillColor:
            Colors.red.withValues(alpha: 0.3).toARGB32(),
        fillOutlineColor: Colors.red.toARGB32(),
      ),
    );

    if (_isEvacuating) {
      await _polylineManager!.create(
        PolylineAnnotationOptions(
          geometry: LineString(coordinates: _route),
          lineColor: Colors.blue.toARGB32(),
          lineWidth: 6,
        ),
      );
    }
  }

  List<Position> _circle(Point c, double r) {
    return List.generate(64, (i) {
      final a = i * 2 * math.pi / 64;
      final dLat = (r / 6371000) * math.cos(a);
      final dLng = (r /
              (6371000 *
                  math.cos(
                      c.coordinates.lat * math.pi / 180))) *
          math.sin(a);

      return Position(
        c.coordinates.lng + dLng * 180 / math.pi,
        c.coordinates.lat + dLat * 180 / math.pi,
      );
    });
  }

  /// ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    final state = _dangerState();

    return Scaffold(
      body: Stack(
        children: [
          MapWidget(
            onMapCreated: _onMapCreated,
            cameraOptions:
                CameraOptions(center: _userLocation, zoom: 14),
            onCameraChangeListener: (_) {
              if (!_showRecenter) {
                setState(() => _showRecenter = true);
              }
            },
          ),

          if (!_isEvacuating)
            Positioned(
              left: 20,
              bottom: 180,
              child: _ManualDPad(onNudge: _nudge),
            ),

          if (_showRecenter)
            Positioned(
              right: 20,
              bottom: 260,
              child: FloatingActionButton(
                backgroundColor: Colors.white,
                onPressed: () {
                  _map?.flyTo(
                    CameraOptions(center: _userLocation, zoom: 16),
                    MapAnimationOptions(duration: 600),
                  );
                  setState(() => _showRecenter = false);
                },
                child: const Icon(Icons.my_location,
                    color: Colors.blue),
              ),
            ),

          _BottomSheet(
            state: state,
            loading: _loadingRoute,
            evacuating: _isEvacuating,
            onStart: _startEvacuation,
          ),
        ],
      ),
    );
  }
}

/// ---------------- COMPONENTS ----------------
class _ManualDPad extends StatelessWidget {
  final Function(double, double) onNudge;
  const _ManualDPad({required this.onNudge});

  @override
  Widget build(BuildContext context) {
    const step = 0.0015;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          IconButton(
              onPressed: () => onNudge(0, step),
              icon: const Icon(Icons.keyboard_arrow_up)),
          Row(
            children: [
              IconButton(
                  onPressed: () => onNudge(-step, 0),
                  icon: const Icon(Icons.keyboard_arrow_left)),
              const SizedBox(width: 20),
              IconButton(
                  onPressed: () => onNudge(step, 0),
                  icon: const Icon(Icons.keyboard_arrow_right)),
            ],
          ),
          IconButton(
              onPressed: () => onNudge(0, -step),
              icon: const Icon(Icons.keyboard_arrow_down)),
        ],
      ),
    );
  }
}

class _BottomSheet extends StatelessWidget {
  final DangerState state;
  final bool loading;
  final bool evacuating;
  final VoidCallback onStart;

  const _BottomSheet({
    required this.state,
    required this.loading,
    required this.evacuating,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final text = switch (state) {
      DangerState.inside => "DANGER: INSIDE ZONE",
      DangerState.near => "WARNING: NEAR ZONE",
      _ => "STATUS: SAFE",
    };

    final color = switch (state) {
      DangerState.inside => Colors.red,
      DangerState.near => Colors.orange,
      _ => Colors.green,
    };

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding:
            const EdgeInsets.fromLTRB(24, 16, 24, 40),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text,
                style: TextStyle(
                    color: color,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SizedBox(
              height: 56,
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ||
                        evacuating ||
                        state == DangerState.safe
                    ? null
                    : onStart,
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: loading
                    ? const CircularProgressIndicator(
                        color: Colors.white)
                    : const Text("START EVACUATION",
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
