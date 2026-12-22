import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/admin_overview.dart';
import '../models/driver_reports.dart';
import '../models/station.dart';
import '../services/account_api.dart';
import '../services/admin_service.dart';
import '../services/app_services.dart';
import '../services/directions_service.dart';
import '../services/location_service.dart';
import '../state/auth_controller.dart';
import '../state/favourites_controller.dart';
import '../state/location_controller.dart';
import '../theme/app_theme.dart';
import '../theme/status_colors.dart';
import 'dialogs/start_charging_dialog.dart';
import 'status_badge.dart';

const String directionsLabel = 'Get directions';
const String startChargingHereLabel = 'Start charging here';
const String notListed = 'Not listed';
const String saveStationLabel = 'Save station';
const String unsaveStationLabel = 'Remove from saved';

/// "22 kW" or "7.4 kW".
String formatKw(double kw) => kw == kw.roundToDouble()
    ? '${kw.round()} kW'
    : '${kw.toStringAsFixed(1)} kW';

/// "today", "yesterday", "5 days ago", "3 months ago" or "2 years ago".
String formatAgo(DateTime time, DateTime now) {
  final days = now.toUtc().difference(time.toUtc()).inDays;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 31) return '$days days ago';
  final months = days ~/ 30;
  if (months < 12) return months == 1 ? '1 month ago' : '$months months ago';
  final years = days ~/ 365;
  return years <= 1 ? '1 year ago' : '$years years ago';
}

/// Whether the station is reported working, so charging can start there.
bool canChargeAt(Station station) => canChargeStatus(station.status);

bool canChargeStatus(String status) => colorForStatus(status) == AppColors.volt;

Future<void> showStationSheet(BuildContext context, Station station) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => StationSheet(
      station: station,
      onStartCharging: () {
        Navigator.of(sheetContext).pop();
        startChargingFlow(context);
      },
    ),
  );
}

class StationSheet extends StatefulWidget {
  const StationSheet({super.key, required this.station, this.onStartCharging});

  final Station station;
  final VoidCallback? onStartCharging;

  @override
  State<StationSheet> createState() => _StationSheetState();
}

class _StationSheetState extends State<StationSheet> {
  bool _opening = false;
  String? _directionsError;
  String? _saveError;

  late DriverReports _reports = widget.station.driverReports;

  /// The status an admin just set here, shown until the map refreshes.
  String? _adminStatus;
  bool _settingStatus = false;
  String? _statusError;

  String get _status => _adminStatus ?? widget.station.status;

  Future<void> _setStatus(AdminStatus? status) async {
    final admin = AdminService(
      context.read<AppServices>().accountApi,
      context.read<AuthController>(),
    );
    setState(() {
      _settingStatus = true;
      _statusError = null;
    });
    try {
      final shown = await admin.setStatus(_station.id!, status);
      if (mounted) setState(() => _adminStatus = shown);
    } on AccountApiException catch (error) {
      if (mounted) setState(() => _statusError = error.message);
    } finally {
      if (mounted) setState(() => _settingStatus = false);
    }
  }

  ReportOutcome? _myReport;
  ReportOutcome? _sendingReport;
  String? _reportError;

  Future<void> _report(ReportOutcome outcome) async {
    final services = context.read<AppServices>();
    final auth = context.read<AuthController>();
    setState(() {
      _sendingReport = outcome;
      _reportError = null;
    });
    try {
      final reports = await services.reportsFor(auth).report(_station, outcome);
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _myReport = outcome;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _reportError = "Couldn't send your report. Try again.");
    } finally {
      if (mounted) setState(() => _sendingReport = null);
    }
  }

  Future<void> _toggleSaved() async {
    final favourites = context.read<FavouritesController>();
    final saving = !favourites.isFavourite(_station);
    setState(() => _saveError = null);
    try {
      await favourites.toggle(_station);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _saveError = saving
            ? "Couldn't save this station. Try again."
            : "Couldn't remove this station. Try again.",
      );
    }
  }

  Station get _station => widget.station;

  Future<void> _getDirections() async {
    final directions = context.read<AppServices>().directions;
    setState(() {
      _opening = true;
      _directionsError = null;
    });
    final apps = await directions.availableApps();
    if (!mounted) return;
    final app = apps.length == 1
        ? apps.single
        : await showModalBottomSheet<NavigationApp>(
            context: context,
            useSafeArea: true,
            builder: (_) => _AppChooser(apps: apps),
          );
    if (app != null) {
      final opened = await directions.open(
        app,
        _station.latitude,
        _station.longitude,
      );
      if (!mounted) return;
      if (!opened) {
        _directionsError =
            "Couldn't open ${app.label}. Check that it's installed and try "
            'again.';
      }
    }
    setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) {
    final station = _station;
    final location = context.watch<LocationController>();
    final now = context.read<AppServices>().clock();
    final distance = location.distanceTo(station);
    final power = station.bestPowerKw;
    final connectorCount = station.totalConnectors;
    final updated = station.statusUpdatedAt;
    final auth = context.watch<AuthController>();
    final isSignedIn = auth.status == AuthStatus.signedIn;
    final isAdmin = auth.user?.isAdmin ?? false;

    final metrics = [
      _Metric(
        key: const Key('metric-distance'),
        icon: Icons.near_me_rounded,
        label: 'Distance',
        value: distance != null
            ? formatDistance(distance)
            : location.isLocating
            ? 'Finding you…'
            : 'Tap to see',
        detail: distance != null
            ? 'Straight line from you'
            : 'Uses your location',
        onTap: distance == null && !location.isLocating
            ? location.locate
            : null,
      ),
      _Metric(
        icon: Icons.bolt_rounded,
        label: 'Max power',
        value: power == null ? notListed : formatKw(power),
        detail: station.connectors.isEmpty
            ? 'Charging type not listed'
            : station.hasDc
            ? 'DC fast charging'
            : 'AC charging',
      ),
      _Metric(
        icon: Icons.ev_station_rounded,
        label: 'Connectors',
        value: connectorCount == null ? notListed : '$connectorCount',
        detail: 'At this station',
      ),
      _Metric(
        icon: Icons.payments_outlined,
        label: 'Price',
        value: station.usageCost ?? notListed,
        detail: 'Set by the operator',
      ),
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          0,
          AppSpace.page,
          AppSpace.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(station.name, style: AppText.title)),
                const SizedBox(width: AppSpace.s),
                _SaveButton(station: station, onPressed: _toggleSaved),
              ],
            ),
            if (_saveError != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(
                  _saveError!,
                  style: AppText.label.copyWith(color: AppColors.danger),
                ),
              ),
            const SizedBox(height: AppSpace.m),
            Wrap(
              spacing: AppSpace.s,
              runSpacing: AppSpace.s,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(label: _status, color: colorForStatus(_status)),
                if (_reports.lastOutcome == ReportOutcome.notWorking)
                  const StatusBadge(
                    key: Key('reported-not-working'),
                    label: 'Drivers report a problem',
                    color: AppColors.danger,
                  ),
                if (updated != null)
                  Text(
                    'Status checked ${formatAgo(updated, now)}',
                    style: AppText.caption,
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.l),
            if (station.address != null)
              _InfoLine(icon: Icons.place_outlined, text: station.address!),
            if (station.operator != null)
              _InfoLine(
                icon: Icons.business_outlined,
                text: 'Run by ${station.operator}',
              ),
            if (station.usageType != null)
              _InfoLine(
                icon: Icons.info_outline_rounded,
                text: station.usageType!,
              ),
            const SizedBox(height: AppSpace.m),
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                final columns = constraints.maxWidth < 320 || textScale > 1.3
                    ? 1
                    : 2;
                final tileWidth =
                    (constraints.maxWidth - AppSpace.m * (columns - 1)) /
                    columns;
                return Wrap(
                  spacing: AppSpace.m,
                  runSpacing: AppSpace.m,
                  children: [
                    for (final metric in metrics)
                      SizedBox(width: tileWidth, child: metric),
                  ],
                );
              },
            ),
            if (location.error != null && distance == null) ...[
              const SizedBox(height: AppSpace.m),
              _LocationProblem(controller: location),
            ],
            if (station.connectors.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xl),
              const Text('Connectors', style: AppText.heading),
              const SizedBox(height: AppSpace.s),
              for (final connector in station.groupedConnectors)
                _ConnectorRow(connector: connector),
            ],
            const SizedBox(height: AppSpace.m),
            const Text(
              'Details from Open Charge Map. Live plug availability is not '
              'shown, so check at the station.',
              style: AppText.caption,
            ),
            const SizedBox(height: AppSpace.xl),
            _DriverReportsSection(
              reports: _reports,
              now: now,
              canReport: isSignedIn && station.id != null,
              myReport: _myReport,
              sending: _sendingReport,
              error: _reportError,
              onReport: _report,
            ),
            const SizedBox(height: AppSpace.xl),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _opening ? null : _getDirections,
                icon: _opening
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Icon(Icons.directions_rounded),
                label: const Text(directionsLabel),
              ),
            ),
            if (_directionsError != null) ...[
              const SizedBox(height: AppSpace.s),
              Text(
                _directionsError!,
                style: AppText.bodyStrong.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpace.s),
            const Text(
              'Opens Waze or Google Maps with this station as the destination.',
              style: AppText.caption,
            ),
            if (widget.onStartCharging != null) ...[
              const SizedBox(height: AppSpace.l),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: canChargeStatus(_status)
                      ? widget.onStartCharging
                      : null,
                  icon: const Icon(Icons.bolt_rounded),
                  label: const Text(startChargingHereLabel),
                ),
              ),
              if (!canChargeStatus(_status)) ...[
                const SizedBox(height: AppSpace.s),
                Text(
                  'Charging can start only at a station reported as '
                  'operational.',
                  style: AppText.caption,
                ),
              ],
            ],
            if (isAdmin && station.id != null) ...[
              const SizedBox(height: AppSpace.xxl),
              _AdminStatusControl(
                status: _status,
                busy: _settingStatus,
                error: _statusError,
                onSet: _setStatus,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AppChooser extends StatelessWidget {
  const _AppChooser({required this.apps});

  final List<NavigationApp> apps;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        0,
        AppSpace.page,
        AppSpace.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Get directions with', style: AppText.heading),
          const SizedBox(height: AppSpace.m),
          for (final app in apps)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(app),
                  icon: Icon(
                    app == NavigationApp.waze
                        ? Icons.navigation_rounded
                        : Icons.map_rounded,
                  ),
                  label: Text(app.label),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LocationProblem extends StatelessWidget {
  const _LocationProblem({required this.controller});

  final LocationController controller;

  @override
  Widget build(BuildContext context) {
    final error = controller.error!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.m),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(error.message, style: AppText.label),
          const SizedBox(height: AppSpace.s),
          TextButton(
            onPressed: error.canOpenSettings
                ? controller.openSettings
                : controller.locate,
            child: Text(error.canOpenSettings ? 'Open settings' : 'Try again'),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.textMuted),
          const SizedBox(width: AppSpace.s),
          Expanded(child: Text(text, style: AppText.body)),
        ],
      ),
    );
  }
}

class _ConnectorRow extends StatelessWidget {
  const _ConnectorRow({required this.connector});

  final StationConnector connector;

  @override
  Widget build(BuildContext context) {
    final details = [
      ?connector.currentType,
      if (connector.powerKw != null) formatKw(connector.powerKw!),
    ].join(', ');
    final quantity = connector.quantity;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.m),
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Row(
          children: [
            Icon(
              connector.isDc
                  ? Icons.electric_bolt_rounded
                  : Icons.power_rounded,
              color: AppColors.volt,
            ),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(connector.type, style: AppText.bodyStrong),
                  if (details.isNotEmpty) Text(details, style: AppText.label),
                ],
              ),
            ),
            if (quantity != null) Text('×$quantity', style: AppText.heading),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceRaised,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: AppColors.textMuted),
                  const SizedBox(width: AppSpace.s),
                  Expanded(child: Text(label, style: AppText.caption)),
                ],
              ),
              const SizedBox(height: AppSpace.s),
              Text(
                value,
                style: AppText.heading.copyWith(
                  color: onTap != null ? AppColors.volt : null,
                ),
              ),
              Text(detail, style: AppText.caption),
            ],
          ),
        ),
      ),
    );
  }
}

/// Heart that saves the station to the account, or removes it.
class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.station, required this.onPressed});

  final Station station;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (context.watch<AuthController>().status != AuthStatus.signedIn) {
      return const SizedBox.shrink();
    }
    final favourites = context.watch<FavouritesController>();
    if (!favourites.canSave(station)) return const SizedBox.shrink();
    final saved = favourites.isFavourite(station);
    return IconButton(
      key: const Key('save-station'),
      tooltip: saved ? unsaveStationLabel : saveStationLabel,
      isSelected: saved,
      onPressed: favourites.isSaving(station) ? null : onPressed,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surfaceRaised,
        minimumSize: const Size.square(48),
      ),
      icon: const Icon(Icons.favorite_border_rounded),
      selectedIcon: const Icon(Icons.favorite_rounded, color: AppColors.volt),
    );
  }
}

/// Headline and detail for [reports], for example "Last report: charged
/// fine, 2 days ago" and "3 charged fine, 1 not working in the last 30 days."
(String, String) describeReports(DriverReports reports, DateTime now) {
  final last = reports.lastOutcome;
  if (reports.total == 0 || last == null) {
    return (
      'No reports from drivers yet',
      'Charged here in the last ${DriverReports.days} days? Tell other '
          'drivers how it went.',
    );
  }
  final at = reports.lastReportedAt;
  final ago = at == null ? '' : ', ${formatAgo(at, now)}';
  return (
    'Last report: ${last.label.toLowerCase()}$ago',
    '${reports.working} charged fine, ${reports.notWorking} not working in '
        'the last ${DriverReports.days} days.',
  );
}

class _DriverReportsSection extends StatelessWidget {
  const _DriverReportsSection({
    required this.reports,
    required this.now,
    required this.canReport,
    required this.myReport,
    required this.sending,
    required this.error,
    required this.onReport,
  });

  final DriverReports reports;
  final DateTime now;
  final bool canReport;
  final ReportOutcome? myReport;
  final ReportOutcome? sending;
  final String? error;
  final ValueChanged<ReportOutcome> onReport;

  @override
  Widget build(BuildContext context) {
    final (headline, detail) = describeReports(reports, now);
    final last = reports.lastOutcome;
    final iconColor = last == null
        ? AppColors.textMuted
        : last == ReportOutcome.working
        ? AppColors.volt
        : AppColors.danger;

    Widget button(ReportOutcome outcome, IconData icon) {
      final chosen = myReport == outcome;
      final busy = sending == outcome;
      final child = busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : Icon(icon);
      final onPressed = sending == null ? () => onReport(outcome) : null;
      return chosen
          ? FilledButton.icon(
              key: ValueKey('report-${outcome.apiValue}'),
              onPressed: onPressed,
              icon: child,
              label: Text(outcome.label),
            )
          : OutlinedButton.icon(
              key: ValueKey('report-${outcome.apiValue}'),
              onPressed: onPressed,
              icon: child,
              label: Text(outcome.label),
            );
    }

    return Column(
      key: const Key('driver-reports'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Driver reports', style: AppText.heading),
        const SizedBox(height: AppSpace.s),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.forum_outlined, color: iconColor),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(headline, style: AppText.bodyStrong),
                  const SizedBox(height: 2),
                  Text(detail, style: AppText.label),
                ],
              ),
            ),
          ],
        ),
        if (canReport) ...[
          const SizedBox(height: AppSpace.m),
          Wrap(
            spacing: AppSpace.s,
            runSpacing: AppSpace.s,
            children: [
              button(ReportOutcome.working, Icons.check_circle_outline_rounded),
              button(ReportOutcome.notWorking, Icons.report_outlined),
            ],
          ),
          const SizedBox(height: AppSpace.s),
          Semantics(
            liveRegion: true,
            child: Text(
              error ??
                  (myReport != null
                      ? 'Thanks. Other drivers can now see your report.'
                      : 'Reports come from JomEco drivers and are not '
                            'checked. A new report replaces your last one.'),
              style: error != null
                  ? AppText.label.copyWith(color: AppColors.danger)
                  : AppText.caption,
            ),
          ),
        ],
      ],
    );
  }
}

/// Admins only: set this station's status by hand, or go back to Open
/// Charge Map's. Drivers see the new status after the map refreshes.
class _AdminStatusControl extends StatelessWidget {
  const _AdminStatusControl({
    required this.status,
    required this.busy,
    required this.error,
    required this.onSet,
  });

  final String status;
  final bool busy;
  final String? error;
  final ValueChanged<AdminStatus?> onSet;

  @override
  Widget build(BuildContext context) {
    Widget choice(String label, AdminStatus? value) {
      final selected = value != null && value.apiValue == status;
      return ChoiceChip(
        key: ValueKey('admin-status-${value?.name ?? 'source'}'),
        label: Text(label),
        selected: selected,
        onSelected: busy || selected ? null : (_) => onSet(value),
        showCheckmark: false,
        labelStyle: AppText.label.copyWith(
          color: selected ? AppColors.onVolt : AppColors.text,
        ),
        selectedColor: AppColors.volt,
        backgroundColor: AppColors.surfaceRaised,
      );
    }

    return Container(
      key: const Key('admin-status'),
      padding: const EdgeInsets.all(AppSpace.l),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.admin_panel_settings_rounded,
                color: AppColors.amber,
              ),
              const SizedBox(width: AppSpace.s),
              const Expanded(
                child: Text('Admin: station status', style: AppText.heading),
              ),
              if (busy)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s),
          const Text(
            'Overrides the Open Charge Map status for every driver.',
            style: AppText.caption,
          ),
          const SizedBox(height: AppSpace.m),
          Wrap(
            spacing: AppSpace.s,
            runSpacing: AppSpace.s,
            children: [
              choice('Operational', AdminStatus.operational),
              choice('Under maintenance', AdminStatus.maintenance),
              choice('Not operational', AdminStatus.notOperational),
              choice('Use Open Charge Map', null),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpace.s),
            Text(
              error!,
              style: AppText.label.copyWith(color: AppColors.danger),
            ),
          ],
        ],
      ),
    );
  }
}
