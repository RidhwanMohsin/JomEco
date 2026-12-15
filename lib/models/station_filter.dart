import '../theme/app_theme.dart';
import '../theme/status_colors.dart';
import 'station.dart';

/// Map filters. Several can be on at once; a station must match them all.
enum StationFilter {
  saved('Saved'),
  working('Working now'),
  dcFast('DC fast'),
  ccs2('CCS2'),
  type2('Type 2');

  const StationFilter(this.label);

  final String label;
}

/// CCS2 is listed by Open Charge Map as "CCS (Type 2)".
bool _isCcs(StationConnector c) => c.type.toUpperCase().contains('CCS');

/// The AC Type 2 plug ("Type 2 (Socket Only)", "Type 2 (Tethered
/// Connector)"), not CCS, which also mentions Type 2.
bool _isType2Ac(StationConnector c) =>
    !_isCcs(c) && c.type.toLowerCase().startsWith('type 2');

/// Whether [station] matches [filter]. Stations that do not list their
/// plugs never match a plug filter.
bool matchesFilter(
  Station station,
  StationFilter filter, {
  required bool Function(Station station) isSaved,
}) => switch (filter) {
  StationFilter.working => colorForStatus(station.status) == AppColors.volt,
  StationFilter.dcFast => station.hasDc,
  StationFilter.ccs2 => station.connectors.any(_isCcs),
  StationFilter.type2 => station.connectors.any(_isType2Ac),
  StationFilter.saved => isSaved(station),
};

/// [stations] that match every filter in [filters].
List<Station> applyFilters(
  List<Station> stations,
  Set<StationFilter> filters, {
  required bool Function(Station station) isSaved,
}) {
  if (filters.isEmpty) return stations;
  return stations
      .where(
        (station) => filters.every(
          (filter) => matchesFilter(station, filter, isSaved: isSaved),
        ),
      )
      .toList(growable: false);
}
