import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/admin_overview.dart';
import '../models/driver_reports.dart';
import '../services/account_api.dart';
import '../services/admin_service.dart';
import '../services/app_services.dart';
import '../state/auth_controller.dart';
import '../theme/app_theme.dart';
import '../theme/status_colors.dart';
import '../widgets/app_card.dart';
import '../widgets/section_header.dart';
import '../widgets/state_views.dart';
import '../widgets/station_sheet.dart';
import '../widgets/status_badge.dart';

/// App totals, hand-set station statuses and recent driver reports.
/// Reached from Wallet > Account by admins only; the server checks too.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final AdminService _admin = AdminService(
    context.read<AppServices>().accountApi,
    context.read<AuthController>(),
  );
  late Future<AdminOverview> _overview = _admin.overview();

  /// Keys of rows being changed, so their buttons show progress.
  final Set<String> _busy = {};

  void _reload() => setState(() {
    // The FutureBuilder shows a failure; ignore() stops it also being
    // reported as unhandled when it fails before the next frame.
    _overview = _admin.overview()..ignore();
  });

  Future<void> _run(
    String key,
    Future<void> Function() action,
    String done,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy.add(key));
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
      _reload();
    } on AccountApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  Future<void> _clearOverride(AdminOverride override) => _run(
    'override-${override.stationId}',
    () => _admin.setStatus(override.stationId, null),
    '${override.stationName} now shows its Open Charge Map status.',
  );

  Future<void> _removeReport(AdminReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove this report?'),
        content: Text(
          '${report.reporterName} said "${report.outcome.label}" at '
          '${report.stationName}. Other drivers will no longer see it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(
      'report-${report.stationId}-${report.userId}',
      () => _admin.deleteReport(report.stationId, report.userId),
      'Report removed.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = context.read<AppServices>().clock();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin tools'),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<AdminOverview>(
          future: _overview,
          builder: (context, snapshot) {
            final error = snapshot.error;
            if (error != null) {
              return Padding(
                padding: const EdgeInsets.all(AppSpace.page),
                child: InlineError(
                  message: error is AccountApiException
                      ? error.message
                      : "Couldn't load admin tools.",
                  onRetry: _reload,
                ),
              );
            }
            final overview = snapshot.data;
            if (overview == null) {
              return const Center(
                child: InlineLoading(message: 'Loading admin tools…'),
              );
            }
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
                await _overview;
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.m,
                  AppSpace.page,
                  AppSpace.xxxl,
                ),
                children: [
                  _Totals(overview: overview),
                  const SizedBox(height: AppSpace.xxxl),
                  const SectionHeader('Status set by hand'),
                  if (overview.overrides.isEmpty)
                    const _Empty(
                      'No station has a hand-set status. Open a station on '
                      'the map to set one.',
                    )
                  else
                    AppCard(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
                      child: Column(
                        children: [
                          for (final o in overview.overrides)
                            _OverrideRow(
                              item: o,
                              busy: _busy.contains('override-${o.stationId}'),
                              onClear: () => _clearOverride(o),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: AppSpace.xxxl),
                  const SectionHeader('Recent driver reports'),
                  if (overview.reports.isEmpty)
                    const _Empty('No driver reports yet.')
                  else
                    AppCard(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
                      child: Column(
                        children: [
                          for (final r in overview.reports)
                            _ReportRow(
                              report: r,
                              now: now,
                              busy: _busy.contains(
                                'report-${r.stationId}-${r.userId}',
                              ),
                              onRemove: () => _removeReport(r),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.overview});

  final AdminOverview overview;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      ('Accounts', overview.users, AppColors.text),
      ('Stations listed', overview.stations, AppColors.text),
      ('Reports, 30 days', overview.reports30Days, AppColors.volt),
      (
        'Problem reports',
        overview.problemReports30Days,
        overview.problemReports30Days > 0 ? AppColors.danger : AppColors.text,
      ),
    ];
    return Wrap(
      spacing: AppSpace.m,
      runSpacing: AppSpace.m,
      children: [
        for (final (label, value, color) in tiles)
          LayoutBuilder(
            builder: (context, _) {
              final width = MediaQuery.sizeOf(context).width;
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              final tileWidth = width < 340 || textScale > 1.3
                  ? width - AppSpace.page * 2
                  : (width - AppSpace.page * 2 - AppSpace.m) / 2;
              return SizedBox(
                width: tileWidth,
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$value',
                        style: AppText.title.copyWith(color: color),
                      ),
                      Text(label, style: AppText.label),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _OverrideRow extends StatelessWidget {
  const _OverrideRow({
    required this.item,
    required this.busy,
    required this.onClear,
  });

  final AdminOverride item;
  final bool busy;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.l,
        vertical: AppSpace.m,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.stationName, style: AppText.bodyStrong),
          const SizedBox(height: AppSpace.xs),
          Wrap(
            spacing: AppSpace.s,
            runSpacing: AppSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusBadge(
                label: item.status,
                color: colorForStatus(item.status),
              ),
              if (item.sourceStatus != null)
                Text(
                  'Open Charge Map: ${item.sourceStatus}',
                  style: AppText.caption,
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s),
          OutlinedButton.icon(
            onPressed: busy ? null : onClear,
            icon: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.undo_rounded),
            label: const Text('Use Open Charge Map status'),
          ),
        ],
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.report,
    required this.now,
    required this.busy,
    required this.onRemove,
  });

  final AdminReport report;
  final DateTime now;
  final bool busy;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final working = report.outcome == ReportOutcome.working;
    final at = report.reportedAt;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.l,
        AppSpace.s,
        AppSpace.xs,
        AppSpace.s,
      ),
      child: Row(
        children: [
          Icon(
            working ? Icons.check_circle_rounded : Icons.report_rounded,
            color: working ? AppColors.volt : AppColors.danger,
          ),
          const SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(report.stationName, style: AppText.bodyStrong),
                Text(
                  '${report.outcome.label}, by ${report.reporterName}'
                  '${at == null ? '' : ', ${formatAgo(at, now)}'}',
                  style: AppText.label,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove report',
            onPressed: busy ? null : onRemove,
            icon: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpace.l),
    child: Text(text, style: AppText.label),
  );
}
