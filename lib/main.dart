import 'package:flutter/material.dart';

import 'screens/map_screen.dart';
import 'services/station_api.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.stationApi});

  /// Injected in tests; the map screen creates its own otherwise.
  final StationApi? stationApi;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EV Charging Map (Auto)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.green),
      home: MapScreen(stationApi: stationApi),
    );
  }
}
