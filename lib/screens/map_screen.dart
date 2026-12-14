import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/station.dart';
import '../services/station_api.dart';

const String loadErrorMessage =
    "Couldn't load charging stations. Check your connection and try again.";
const String refreshErrorMessage =
    "Couldn't refresh stations. Showing the last loaded data.";

/// Marker colour for a station status (case-insensitive).
Color colorForStatus(String status) {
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

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.stationApi});

  /// Injected in tests; a default [StationApi] is created otherwise.
  final StationApi? stationApi;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  static const Duration _refreshInterval = Duration(seconds: 30);

  final MapController _mapController = MapController();
  late final StationApi _api;
  late final bool _ownsApi;
  List<Station> _stations = [];
  bool _isLoading = true;
  bool _isFetching = false;
  String? _errorMessage;
  Timer? _refreshTimer;
  double _currentZoom = 7.5;

  // Center the initial map view on Johor.
  final double centerLat = 2.0;
  final double centerLng = 103.5;

  @override
  void initState() {
    super.initState();
    _ownsApi = widget.stationApi == null;
    _api = widget.stationApi ?? StationApi();
    WidgetsBinding.instance.addObserver(this);
    _fetchStations();
    _startAutoRefresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        if (_refreshTimer == null) {
          _fetchStations(showLoading: false);
          _startAutoRefresh();
        }
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _stopAutoRefresh();
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(_refreshInterval, (_) {
      _fetchStations(showLoading: false);
    });
  }

  void _stopAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  List<Marker> _buildMarkers() {
    if (_stations.isEmpty) return const [];

    if (_currentZoom >= 11) {
      return _stations.map(_buildStationMarker).toList(growable: false);
    }

    final cellSize = 360 / (256 * (1 << _currentZoom.floor())) * 90;
    final clusters = <String, List<Station>>{};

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

  Marker _buildStationMarker(Station station) {
    final statusColor = colorForStatus(station.status);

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

    if (showLoading) {
      setState(() => _isLoading = true);
    }

    try {
      final stations = await _api.fetchStations();
      if (!mounted) return;
      setState(() {
        _stations = stations;
        _errorMessage = null;
        _isLoading = false;
      });
    } catch (error, stackTrace) {
      developer.log(
        'Failed to load stations',
        name: 'jomcharge.stations',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() {
        // Keep the last loaded stations on screen.
        _errorMessage = _stations.isEmpty
            ? loadErrorMessage
            : refreshErrorMessage;
        _isLoading = false;
      });
    } finally {
      _isFetching = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopAutoRefresh();
    if (_ownsApi) _api.close();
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
                userAgentPackageName: 'com.example.jomcharge',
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
          if (_errorMessage != null && !_isLoading)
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _fetchStations,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
