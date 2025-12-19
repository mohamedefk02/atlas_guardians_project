import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import 'screens/crisis_map/crisis_map_screen.dart';

// main.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const String myToken = 'pk.eyJ1IjoibW9mYTE1IiwiYSI6ImNtajV5c2R1MTFpd2szbHF1b2RmNzY2eWgifQ.NbF8MK88o5huhRw3YXF5Ew';
  
  MapboxOptions.setAccessToken(myToken);
  runApp(const MyApp(token: myToken));
}

class MyApp extends StatelessWidget {
  final String token;
  const MyApp({super.key, required this.token});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      // Pass the token down or use a global config class
      home: RealCrisisMapScreen(accessToken: token),
    );
  }
}