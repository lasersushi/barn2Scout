import 'package:barn2scout/features/settings/cubit/settings_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../data/models/pit_scouting_record.dart';
import '../../../data/models/scouting_record.dart';
import '../../../data/repositories/assignment_repository.dart';
import '../../../data/repositories/match_repository.dart';
import '../../../data/repositories/pit_scouting_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/scouting_repository.dart';
import '../../../data/repositories/sync_repository.dart';
import '../../../data/repositories/team_repository.dart';
import '../../leaderboard/cubit/leaderboard_cubit.dart';
import '../../leaderboard/view/leaderboard_tab.dart';
import '../../management/cubit/my_matches_cubit.dart';
import '../../management/cubit/my_tasks_cubit.dart';
import '../../management/view/my_matches_section.dart';
import '../../management/view/my_tasks_section.dart';
import '../../scouting/view/pit_form_page.dart';
import '../../scouting/view/scouting_form_page.dart';
import '../../auth/cubit/auth_cubit.dart';
import '../../sync/cubit/sync_cubit.dart';
import '../cubit/pit_records_cubit.dart';
import '../cubit/records_cubit.dart';
import '../widgets/new_record_dialog.dart';
import 'pit_record_detail_page.dart';
import 'qr_scan_page.dart';
import 'record_detail_page.dart';

class RecordsPage extends StatelessWidget {
  const RecordsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
            create: (ctx) => RecordsCubit(
                  ctx.read<ScoutingRepository>(),
                  ctx.read<ScheduleRepository>(),
                )..init()),
        BlocProvider(
            create: (ctx) => PitRecordsCubit(
                  ctx.read<PitScoutingRepository>(),
                  ctx.read<ScheduleRepository>(),
                )..init()),
        BlocProvider(
            create: (ctx) => MyTasksCubit(
                  ctx.read<AssignmentRepository>(),
                  ctx.read<ScheduleRepository>(),
                  ctx.read<PitScoutingRepository>(),
                  ctx.read<TeamRepository>(),
                )..init()),
        BlocProvider(
            create: (ctx) => MyMatchesCubit(
                  ctx.read<AssignmentRepository>(),
                  ctx.read<ScheduleRepository>(),
                  ctx.read<ScoutingRepository>(),
                  ctx.read<MatchRepository>(),
                )..init()),
        BlocProvider(
            create: (ctx) => LeaderboardCubit(
                  ctx.read<ScoutingRepository>(),
                  ctx.read<PitScoutingRepository>(),
                  ctx.read<AssignmentRepository>(),
                  ctx.read<ScheduleRepository>(),
                )..init()),
      ],
      // Re-detect the comp when the event override changes in Settings —
      // this page lives in an IndexedStack, so it's never rebuilt on its own.
      child: BlocListener<SettingsCubit, SettingsState>(
        listenWhen: (prev, curr) =>
            prev.eventKeyOverride != curr.eventKeyOverride,
        listener: (context, _) {
          context.read<RecordsCubit>().init();
          context.read<PitRecordsCubit>().init();
          context.read<MyTasksCubit>().init();
          context.read<MyMatchesCubit>().init();
          context.read<LeaderboardCubit>().init();
        },
        child: const _RecordsView(),
      ),
    );
  }
}

class _RecordsView extends StatefulWidget {
  const _RecordsView();

  @override
  State<_RecordsView> createState() => _RecordsViewState();
}

class _RecordsViewState extends State<_RecordsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    _tab.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Records'),
        actions: [
          BlocBuilder<SyncCubit, SyncState>(
            builder: (context, sync) {
              if (sync is SyncInProgress) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              return IconButton(
                icon: Icon(sync is SyncError
                    ? Icons.sync_problem_outlined
                    : Icons.sync_outlined),
                tooltip: 'Sync with cloud',
                onPressed: () => context.read<SyncCubit>().syncNow(),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan QR code',
            onPressed: () => QrScanPage.push(context),
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(icon: Icon(Icons.sports_score_outlined), text: 'Match'),
            Tab(icon: Icon(Icons.build_outlined), text: 'Pit'),
            Tab(icon: Icon(Icons.emoji_events_outlined), text: 'Leaderboard'),
          ],
        ),
      ),
      // Hidden when there's no active comp — a record created then would be
      // keyed to a past event and instantly invisible — and on the
      // Leaderboard tab, which has nothing to create.
      floatingActionButton: BlocBuilder<RecordsCubit, RecordsState>(
        builder: (context, state) {
          if (state is RecordsNoEvent || _tab.index == 2) {
            return const SizedBox.shrink();
          }
          return FloatingActionButton.extended(
            onPressed: () => _startNewRecord(context),
            icon: const Icon(Icons.add),
            label: Text(_tab.index == 0 ? 'Scout' : 'Pit Scout'),
          );
        },
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _MatchRecordsList(),
          _PitRecordsList(),
          LeaderboardTab(),
        ],
      ),
    );
  }

  Future<void> _startNewRecord(BuildContext context) async {
    if (_tab.index == 1) {
      // Pit scouting — ask for team only
      final request = await showDialog<NewRecordRequest>(
        context: context,
        builder: (_) => const NewRecordDialog(isPit: true),
      );
      if (request == null || !context.mounted) return;
      await Navigator.of(context).push(
        PitFormPage.route(
          teamNumber: request.teamNumber,
          eventKey: request.eventKey,
          scouterName: request.scouterName,
        ),
      );
    } else {
      final request = await showDialog<NewRecordRequest>(
        context: context,
        builder: (_) => const NewRecordDialog(isPit: false),
      );
      if (request == null || !context.mounted) return;
      await Navigator.of(context).push(
        ScoutingFormPage.route(
          isMatch: request.isMatch,
          teamNumber: request.teamNumber,
          match: request.match,
          station: request.station,
          eventKey: request.eventKey,
          scouterName: request.scouterName,
        ),
      );
    }
  }
}

// ── No-event empty state ──────────────────────────────────────────────────────

/// Shown when there's no active or upcoming comp. Records from past comps
/// still exist — they're just filtered from view.
class _NoEventState extends StatelessWidget {
  const _NoEventState();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy_outlined,
                size: 48, color: cs.onSurfaceVariant),
            const SizedBox(height: 12),
            const Text(
              'No active competition.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Records will appear here\nduring your next comp.',
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Match records list ────────────────────────────────────────────────────────

class _MatchRecordsList extends StatelessWidget {
  const _MatchRecordsList();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecordsCubit, RecordsState>(
      builder: (context, state) {
        return switch (state) {
          RecordsLoading() =>
            const Center(child: CircularProgressIndicator()),
          RecordsNoEvent() => const _NoEventState(),
          RecordsLoaded(:final records) when records.isEmpty => const Column(
              children: [
                MyMatchesSection(),
                Expanded(
                  child: Center(
                    child: Text(
                      'No match records yet.\nTap "Scout" to add one.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          RecordsLoaded(:final records) => Column(
              children: [
                const MyMatchesSection(),
                Expanded(
                  child: ListView.separated(
                    itemCount: records.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) =>
                        _MatchRecordTile(record: records[index]),
                  ),
                ),
              ],
            ),
        };
      },
    );
  }
}

class _MatchRecordTile extends StatelessWidget {
  const _MatchRecordTile({required this.record});

  final ScoutingRecord record;

  @override
  Widget build(BuildContext context) {
    final when = DateFormat('MMM d · h:mm a').format(record.timestamp);
    final isAdmin = context.read<AuthCubit>().state is AuthAuthenticatedAdmin || context.read<AuthCubit>().state is AuthAuthenticatedSuperAdmin;

    final tile = ListTile(
      onTap: () => RecordDetailPage.push(context, record),
      leading: CircleAvatar(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Text('${record.teamNumber}'),
          ),
        ),
      ),
      title: Text('Team ${record.teamNumber} · ${record.match.label}'),
      subtitle: Text('${record.scouterName} · $when'),
      trailing: Icon(
        record.synced ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
        color: record.synced
            ? Colors.green
            : Theme.of(context).colorScheme.outline,
      ),
    );

    if (!isAdmin) return tile;

    return Dismissible(
      key: ValueKey(record.uuid),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) =>
          context.read<SyncRepository>().deleteRecord(record.uuid),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: Theme.of(context).colorScheme.error,
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: tile,
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete record?'),
        content: Text(
          'Team ${record.teamNumber} · ${record.match.label} will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

// ── Pit records list ──────────────────────────────────────────────────────────

class _PitRecordsList extends StatelessWidget {
  const _PitRecordsList();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PitRecordsCubit, PitRecordsState>(
      builder: (context, state) {
        return switch (state) {
          PitRecordsLoading() =>
            const Center(child: CircularProgressIndicator()),
          PitRecordsNoEvent() => const _NoEventState(),
          PitRecordsLoaded(:final records) when records.isEmpty =>
            const Column(
              children: [
                MyTasksSection(),
                Expanded(
                  child: Center(
                    child: Text(
                      'No pit records yet.\nTap "Pit Scout" to add one.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          PitRecordsLoaded(:final records) => Column(
              children: [
                const MyTasksSection(),
                Expanded(
                  child: ListView.separated(
                    itemCount: records.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) =>
                        _PitRecordTile(record: records[index]),
                  ),
                ),
              ],
            ),
        };
      },
    );
  }
}

class _PitRecordTile extends StatelessWidget {
  const _PitRecordTile({required this.record});

  final PitScoutingRecord record;

  @override
  Widget build(BuildContext context) {
    final when = DateFormat('MMM d · h:mm a').format(record.timestamp);
    final isAdmin = context.read<AuthCubit>().state is AuthAuthenticatedAdmin || context.read<AuthCubit>().state is AuthAuthenticatedSuperAdmin;

    final tile = ListTile(
      onTap: () => PitRecordDetailPage.push(context, record),
      leading: CircleAvatar(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Text('${record.teamNumber}'),
          ),
        ),
      ),
      title: Text('Team ${record.teamNumber} · Pit'),
      subtitle: Text('${record.scouterName} · $when'),
      trailing: Icon(
        record.synced ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
        color: record.synced
            ? Colors.green
            : Theme.of(context).colorScheme.outline,
      ),
    );

    if (!isAdmin) return tile;

    return Dismissible(
      key: ValueKey(record.uuid),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) =>
          context.read<SyncRepository>().deletePitRecord(record.uuid),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: Theme.of(context).colorScheme.error,
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: tile,
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete pit record?'),
        content: Text(
          'Pit record for Team ${record.teamNumber} will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
