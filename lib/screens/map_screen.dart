import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../models/station.dart';
import '../models/station_filter.dart';
import '../services/app_services.dart';
import '../services/location_service.dart';
import '../services/station_api.dart';
import '../state/favourites_controller.dart';
import '../state/location_controller.dart';
import '../theme/app_theme.dart';
import '../theme/status_colors.dart';
import '../widgets/station_sheet.dart';

const String loadErrorMessage =
    "Couldn't load charging stations. Check your connection and try again.";
const String refreshErrorMessage =
    "Couldn't refresh stations. Showing the last loaded data.";
const String airQualityPlaceholderMessage =
    'The air quality map layer is a placeholder. No readings are shown on '
    'the map yet.';

/// Beyond this, the nearest station is not "near you".
const double farFromStationsKm = 100;

enum MapLayer { evChargers, airQuality }

/// Stations whose name contains [query], ignoring case and outer spaces.
List<Station> filterStations(List<Station> stations, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return stations;
  return stations
      .where((station) => station.name.toLowerCase().contains(needle))
      .toList(growable: false);
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.onSignIn});

  final VoidCallback? onSignIn;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  static const Duration _refreshInterval = Duration(seconds: 30);

  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  late final StationApi _api;
  List<Station> _stations = [];
  bool _isLoading = true;
  bool _isFetching = false;
  String? _errorMessage;
  Timer? _refreshTimer;
  double _currentZoom = 7.5;
  String _query = '';
  final Set<StationFilter> _filters = {};
  MapLayer _layer = MapLayer.evChargers;
  bool _locationNoticeDismissed = false;
  bool _nearestDismissed = false;

  // Center the initial map view on Johor.
  final double centerLat = 2.0;
  final double centerLng = 103.5;

  @override
  void initState() {
    super.initState();
    _api = context.read<AppServices>().stationApi;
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

  List<Marker> _buildMarkers(List<Station> stations) {
    if (stations.isEmpty) return const [];

    if (_currentZoom >= 11) {
      return stations.map(_buildStationMarker).toList(growable: false);
    }

    final cellSize = 360 / (256 * (1 << _currentZoom.floor())) * 90;
    final clusters = <String, List<Station>>{};

    for (final station in stations) {
      final longitudeIndex = (station.longitude / cellSize).floor();
      final latitudeIndex = (station.latitude / cellSize).floor();
      final key = '$longitudeIndex:$latitudeIndex';
      clusters.putIfAbsent(key, () => []).add(station);
    }

    return clusters.values
        .map((group) {
          if (group.length == 1) {
            return _buildStationMarker(group.single);
          }

          final latitude =
              group.fold<double>(0, (sum, station) => sum + station.latitude) /
              group.length;
          final longitude =
              group.fold<double>(0, (sum, station) => sum + station.longitude) /
              group.length;
          final point = LatLng(latitude, longitude);

          return Marker(
            point: point,
            width: 56,
            height: 56,
            child: Semantics(
              button: true,
              label: '${group.length} stations. Zoom in',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => _mapController.move(
                  point,
                  (_currentZoom + 2).clamp(11, 18),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.volt,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.ink, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.volt.withValues(alpha: 0.45),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${group.length}',
                    style: AppText.heading.copyWith(color: AppColors.onVolt),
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
      width: 48,
      height: 48,
      child: Semantics(
        key: ValueKey('station-marker-${station.id ?? station.name}'),
        button: true,
        label: '${station.name}, ${station.status}',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => showStationSheet(context, station),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: statusColor, width: 2.5),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.ev_station_rounded, color: statusColor, size: 24),
          ),
        ),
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

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _clearSearchAndFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filters.clear();
    });
  }

  void _toggleFilter(StationFilter filter) => setState(() {
    if (!_filters.remove(filter)) _filters.add(filter);
  });

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopAutoRefresh();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    final location = context.read<LocationController>();
    setState(() {
      _locationNoticeDismissed = false;
      _nearestDismissed = false;
    });
    final position = await location.locate();
    if (!mounted || position == null) return;
    _mapController.move(
      LatLng(position.latitude, position.longitude),
      _currentZoom < 12 ? 12 : _currentZoom,
    );
  }

  Widget? _bottomCard(List<Station> visible, LocationController location) {
    final locationError = location.error;
    if (locationError != null && !_locationNoticeDismissed) {
      return _OverlayCard(
        icon: Icons.location_off_rounded,
        iconColor: AppColors.amber,
        title: locationError.message,
        actionLabel: locationError.canOpenSettings
            ? 'Open settings'
            : 'Try again',
        actionIcon: locationError.canOpenSettings
            ? Icons.settings_rounded
            : Icons.my_location_rounded,
        onAction: locationError.canOpenSettings
            ? location.openSettings
            : _locate,
        onClose: () => setState(() => _locationNoticeDismissed = true),
      );
    }
    if (_layer == MapLayer.airQuality) {
      return const _OverlayCard(
        icon: Icons.air_rounded,
        iconColor: AppColors.sky,
        title: 'Air quality layer: coming soon',
        message: airQualityPlaceholderMessage,
      );
    }
    if (_isLoading) return null;
    if (_errorMessage != null) {
      return _OverlayCard(
        icon: Icons.cloud_off_rounded,
        iconColor: AppColors.danger,
        title: _errorMessage!,
        actionLabel: 'Retry',
        actionIcon: Icons.refresh_rounded,
        onAction: _fetchStations,
      );
    }
    if (_stations.isEmpty) {
      return _OverlayCard(
        icon: Icons.ev_station_rounded,
        iconColor: AppColors.textMuted,
        title: 'No charging stations to show yet.',
        actionLabel: 'Refresh',
        actionIcon: Icons.refresh_rounded,
        onAction: _fetchStations,
      );
    }
    if (visible.isEmpty) {
      final searching = _query.trim().isNotEmpty;
      if (_filters.isEmpty) {
        return _OverlayCard(
          icon: Icons.search_off_rounded,
          iconColor: AppColors.textMuted,
          title: 'No stations named "${_query.trim()}".',
          message:
              'Check the spelling or clear the search to see all stations.',
          actionLabel: 'Clear search',
          actionIcon: Icons.close_rounded,
          onAction: _clearSearch,
        );
      }
      final onlySaved =
          _filters.length == 1 &&
          _filters.contains(StationFilter.saved) &&
          !searching;
      return _OverlayCard(
        key: const Key('no-filter-match'),
        icon: Icons.filter_alt_off_rounded,
        iconColor: AppColors.textMuted,
        title: onlySaved
            ? 'No saved stations yet.'
            : 'No stations match ${searching ? 'your search and ' : ''}these '
                  'filters.',
        message: onlySaved
            ? 'Open a station and tap the heart to save it here.'
            : 'Some stations do not list their plugs, so they are hidden '
                  'by plug filters.',
        actionLabel: searching ? 'Clear search and filters' : 'Clear filters',
        actionIcon: Icons.close_rounded,
        onAction: _clearSearchAndFilters,
      );
    }
    final here = location.position;
    if (here != null && !_nearestDismissed) {
      final nearest = location.nearestFirst(visible).first;
      final distance = location.distanceTo(nearest)!;
      final farAway = distance > farFromStationsKm;
      return _OverlayCard(
        key: const Key('nearest-card'),
        icon: farAway ? Icons.travel_explore_rounded : Icons.near_me_rounded,
        iconColor: farAway ? AppColors.amber : AppColors.volt,
        title: farAway ? 'No chargers near you' : nearest.name,
        message: farAway
            ? 'JomEco lists stations in Johor. The closest is '
                  '${nearest.name}, ${formatDistance(distance)} away.'
            : 'Nearest charger${_query.trim().isEmpty && _filters.isEmpty ? '' : ' in results'}, '
                  '${formatDistance(distance)} away in a straight line.',
        actionLabel: 'View station',
        actionIcon: Icons.ev_station_rounded,
        onAction: () {
          _mapController.move(
            LatLng(nearest.latitude, nearest.longitude),
            _currentZoom < 14 ? 14 : _currentZoom,
          );
          showStationSheet(context, nearest);
        },
        onClose: () => setState(() => _nearestDismissed = true),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final location = context.watch<LocationController>();
    final favourites = context.watch<FavouritesController>();
    final visible = applyFilters(
      filterStations(_stations, _query),
      _filters,
      isSaved: favourites.isFavourite,
    );
    final bottomCard = _bottomCard(visible, location);
    final here = location.position;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: LatLng(centerLat, centerLng),
            initialZoom: 7.5,
            backgroundColor: AppColors.ink,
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
              userAgentPackageName: 'my.jomcharge.app',
              maxNativeZoom: 18,
              tileBuilder: darkModeTileBuilder,
            ),
            if (_layer == MapLayer.evChargers)
              MarkerLayer(markers: _buildMarkers(visible)),
            if (here != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: LatLng(here.latitude, here.longitude),
                    width: 28,
                    height: 28,
                    child: Semantics(
                      key: const Key('my-location-dot'),
                      label: 'Your location',
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.sky,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.sky.withValues(alpha: 0.5),
                              blurRadius: 12,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.l),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(() => _query = value),
                        onTapOutside: (_) => FocusScope.of(context).unfocus(),
                        textInputAction: TextInputAction.search,
                        style: AppText.body,
                        decoration: InputDecoration(
                          hintText: 'Search stations by name',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close_rounded),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s),
                    _SquareButton(
                      tooltip: 'Show my location',
                      busy: location.isLocating,
                      icon: here == null
                          ? Icons.location_searching_rounded
                          : Icons.my_location_rounded,
                      onPressed: _locate,
                    ),
                    const SizedBox(width: AppSpace.s),
                    _SquareButton(
                      tooltip: 'Refresh stations',
                      busy: _isLoading,
                      icon: Icons.refresh_rounded,
                      onPressed: _fetchStations,
                    ),
                    if (widget.onSignIn != null) ...[
                      const SizedBox(width: AppSpace.s),
                      _SquareButton(
                        tooltip: 'Sign in',
                        busy: false,
                        icon: Icons.login_rounded,
                        onPressed: widget.onSignIn!,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpace.s),
                _LayerToggle(
                  value: _layer,
                  onChanged: (layer) => setState(() => _layer = layer),
                ),
                if (_layer == MapLayer.evChargers) ...[
                  const SizedBox(height: AppSpace.s),
                  _FilterBar(selected: _filters, onToggle: _toggleFilter),
                ],
                // The status card shares this column with the controls, so
                // on small screens or large text it scrolls instead of
                // covering them. Empty space here lets map gestures through.
                Expanded(
                  child: Align(
                    alignment: _isLoading && _stations.isEmpty
                        ? Alignment.center
                        : Alignment.bottomCenter,
                    child: _isLoading && _stations.isEmpty
                        ? const SingleChildScrollView(
                            padding: EdgeInsets.only(top: AppSpace.m),
                            child: _OverlayCard(
                              icon: Icons.ev_station_rounded,
                              iconColor: AppColors.volt,
                              title: 'Loading charging stations…',
                              showProgress: true,
                            ),
                          )
                        : bottomCard == null
                        ? null
                        : SingleChildScrollView(
                            padding: const EdgeInsets.only(top: AppSpace.m),
                            child: bottomCard,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.tooltip,
    required this.busy,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final bool busy;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: kLargeTapTarget,
      child: Material(
        color: AppColors.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: const BorderSide(color: AppColors.outline),
        ),
        child: IconButton(
          tooltip: tooltip,
          onPressed: busy ? null : onPressed,
          icon: busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : Icon(icon),
        ),
      ),
    );
  }
}

class _LayerToggle extends StatelessWidget {
  const _LayerToggle({required this.value, required this.onChanged});

  final MapLayer value;
  final ValueChanged<MapLayer> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget segment(MapLayer layer, IconData icon, String label) {
      final selected = value == layer;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          child: Material(
            color: selected ? AppColors.volt : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.chip + 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.chip + 2),
              onTap: () => onChanged(layer),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.s,
                    vertical: AppSpace.s,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color: selected
                            ? AppColors.onVolt
                            : AppColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: AppText.label.copyWith(
                            color: selected ? AppColors.onVolt : AppColors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpace.xs),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          segment(MapLayer.evChargers, Icons.ev_station_rounded, 'EV Chargers'),
          const SizedBox(width: AppSpace.xs),
          segment(MapLayer.airQuality, Icons.air_rounded, 'Air Quality'),
        ],
      ),
    );
  }
}

class _OverlayCard extends StatelessWidget {
  const _OverlayCard({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.onClose,
    this.showProgress = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  /// Shows a close button when set.
  final VoidCallback? onClose;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 8,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: iconColor),
                const SizedBox(width: AppSpace.m),
                Expanded(child: Text(title, style: AppText.bodyStrong)),
                if (onClose != null)
                  SizedBox.square(
                    dimension: 32,
                    child: IconButton(
                      tooltip: 'Close',
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      onPressed: onClose,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
              ],
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpace.xs),
              Padding(
                padding: const EdgeInsets.only(left: 36),
                child: Text(message!, style: AppText.label),
              ),
            ],
            if (showProgress) ...[
              const SizedBox(height: AppSpace.m),
              const LinearProgressIndicator(),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpace.m),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onAction,
                  icon: Icon(actionIcon ?? Icons.refresh_rounded),
                  label: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One row of filter chips that scrolls sideways when it doesn't fit.
class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.selected, required this.onToggle});

  final Set<StationFilter> selected;
  final ValueChanged<StationFilter> onToggle;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in StationFilter.values) ...[
            FilterChip(
              key: ValueKey('filter-${filter.name}'),
              label: Text(filter.label),
              selected: selected.contains(filter),
              onSelected: (_) => onToggle(filter),
              showCheckmark: false,
              avatar: filter == StationFilter.saved
                  ? Icon(
                      selected.contains(filter)
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 18,
                    )
                  : null,
              labelStyle: AppText.label.copyWith(
                color: selected.contains(filter)
                    ? AppColors.onVolt
                    : AppColors.text,
              ),
              backgroundColor: AppColors.surface,
              selectedColor: AppColors.volt,
              side: BorderSide(
                color: selected.contains(filter)
                    ? AppColors.volt
                    : AppColors.outline,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.chip + 2),
              ),
              materialTapTargetSize: MaterialTapTargetSize.padded,
            ),
            const SizedBox(width: AppSpace.s),
          ],
        ],
      ),
    );
  }
}
