import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;

const _apiEndpoint = String.fromEnvironment(
  'API_ENDPOINT',
  defaultValue: 'http://10.0.2.2:8080/get_stations.php',
);

class _Station {
  const _Station({
    required this.name,
    required this.status,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String status;
  final double latitude;
  final double longitude;
}

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EV Charging Map (Auto)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.green),
      home: const MapScreen(),
    );
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  List<_Station> _stations = [];
  bool _isLoading = true;
  bool _isFetching = false;
  String? _errorMessage;
  Timer? _refreshTimer;
  double _currentZoom = 7.5;

  // Center the initial map view on Johor.
  final double centerLat = 2.0;
  final double centerLng = 103.5;

  Color _colorForStatus(String status) {
    final normalizedStatus = status.trim().toLowerCase();
    if (normalizedStatus.contains('maintenance') ||
        normalizedStatus.contains('planned')) {
      return Colors.orange;
    }
    if (normalizedStatus.contains('not operational') ||
        normalizedStatus.contains('unavailable') ||
        normalizedStatus.contains('offline')) {
      return Colors.red;
    }
    if (normalizedStatus.contains('operational') ||
        normalizedStatus.contains('available')) {
      return Colors.green;
    }
    return Colors.blueGrey;
  }

  @override
  void initState() {
    super.initState();
    _fetchStations();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _fetchStations(showLoading: false);
    });
  }

  List<Marker> _buildMarkers() {
    if (_stations.isEmpty) return const [];

    if (_currentZoom >= 11) {
      return _stations.map(_buildStationMarker).toList(growable: false);
    }

    final cellSize = 360 / (256 * (1 << _currentZoom.floor())) * 90;
    final clusters = <String, List<_Station>>{};

    for (final station in _stations) {
      final longitudeIndex = (station.longitude / cellSize).floor();
      final latitudeIndex = (station.latitude / cellSize).floor();
      final key = '$longitudeIndex:$latitudeIndex';
      clusters.putIfAbsent(key, () => []).add(station);
    }

    return clusters.values
        .map((stations) {
          if (stations.length == 1) {
            return _buildStationMarker(stations.single);
          }

          final latitude =
              stations.fold<double>(
                0,
                (sum, station) => sum + station.latitude,
              ) /
              stations.length;
          final longitude =
              stations.fold<double>(
                0,
                (sum, station) => sum + station.longitude,
              ) /
              stations.length;
          final point = LatLng(latitude, longitude);

          return Marker(
            point: point,
            width: 55,
            height: 55,
            child: GestureDetector(
              onTap: () =>
                  _mapController.move(point, (_currentZoom + 2).clamp(11, 18)),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${stations.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        })
        .toList(growable: false);
  }

  Marker _buildStationMarker(_Station station) {
    final statusColor = _colorForStatus(station.status);

    return Marker(
      point: LatLng(station.latitude, station.longitude),
      width: 45,
      height: 45,
      child: GestureDetector(
        onTap: () {
          showModalBottomSheet(
            context: context,
            builder: (context) => Container(
              padding: const EdgeInsets.all(20),
              height: 180,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    station.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.flash_on, color: statusColor),
                      const SizedBox(width: 8),
                      Text(
                        'Status: ${station.status}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ).copyWith(color: statusColor),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
        child: Icon(Icons.ev_station, color: statusColor, size: 40),
      ),
    );
  }

  Future<void> _fetchStations({bool showLoading = true}) async {
    if (_isFetching) return;
    _isFetching = true;

    setState(() {
      if (showLoading) _isLoading = true;
      _errorMessage = null;
    });

    try {
      final url = Uri.parse(_apiEndpoint);
      final response = await http
          .get(url, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        if (!mounted) return;
        setState(() {
          _errorMessage = 'Server error (${response.statusCode})';
          _isLoading = false;
        });
        return;
      }

      final data = json.decode(response.body);
      if (data is! List) {
        throw const FormatException('Expected a JSON array of stations.');
      }

      final fetchedStations = <_Station>[];
      for (final item in data) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid station data from server.');
        }

        final lat = double.tryParse(item['latitude']?.toString() ?? '');
        final lng = double.tryParse(item['longitude']?.toString() ?? '');
        if (lat == null ||
            lng == null ||
            !lat.isFinite ||
            !lng.isFinite ||
            lat < -90 ||
            lat > 90 ||
            lng < -180 ||
            lng > 180) {
          continue;
        }

        final title = item['name']?.toString().trim();
        final stationName = title == null || title.isEmpty
            ? 'Stesen EV'
            : title;
        final stationStatus = item['status']?.toString().trim();
        final status = stationStatus == null || stationStatus.isEmpty
            ? 'Unknown'
            : stationStatus;
        fetchedStations.add(
          _Station(
            name: stationName,
            status: status,
            latitude: lat,
            longitude: lng,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _stations = fetchedStations;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load stations: $e';
        _isLoading = false;
      });
    } finally {
      _isFetching = false;
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('⚡ EV Charging Map (Auto)'),
        backgroundColor: Colors.green,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchStations,
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: LatLng(centerLat, centerLng),
              initialZoom: 7.5,
              onPositionChanged: (position, hasGesture) {
                final zoom = position.zoom;
                if ((zoom - _currentZoom).abs() > 0.01) {
                  setState(() => _currentZoom = zoom);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.flutter_application_2',
                maxNativeZoom: 18,
              ),
              MarkerLayer(markers: _buildMarkers()),
            ],
          ),
          if (_isLoading)
            Container(
              color: Colors.black26,
              child: const Center(child: CircularProgressIndicator()),
            ),
          if (_errorMessage != null)
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
