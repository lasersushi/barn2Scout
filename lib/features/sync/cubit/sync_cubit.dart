import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/pit_scouting_record.dart';
import '../../../data/models/scouting_record.dart';
import '../../../data/repositories/assignment_repository.dart';
import '../../../data/repositories/pit_scouting_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/scouting_repository.dart';
import '../../../data/repositories/sync_repository.dart';

sealed class SyncState {
  const SyncState();
}

class SyncIdle extends SyncState {
  const SyncIdle();
}

class SyncInProgress extends SyncState {
  const SyncInProgress();
}

class SyncDone extends SyncState {
  const SyncDone();
}

class SyncError extends SyncState {
  const SyncError(this.message);
  final String message;
}

class SyncCubit extends Cubit<SyncState> {
  SyncCubit(
    this._sync,
    this._schedule,
    this._scouting,
    this._pitScouting,
    this._assignments, {
    required this._syncPicklists,
  }) : super(const SyncIdle()) {
    _startPeriodicPull();
    _watchForNewRecords();
    _watchForNewPitRecords();
  }

  final SyncRepository _sync;
  final ScheduleRepository _schedule;
  final ScoutingRepository _scouting;
  final PitScoutingRepository _pitScouting;
  final AssignmentRepository _assignments;

  /// Picklists are admin-only (and RLS-protected), so regular scouters'
  /// devices never push or pull them.
  final bool _syncPicklists;

  Timer? _pullTimer;
  StreamSubscription<List<ScoutingRecord>>? _recordSub;
  StreamSubscription<List<PitScoutingRecord>>? _pitRecordSub;
  int _lastUnsyncedCount = 0;
  int _lastUnsyncedPitCount = 0;

  void _startPeriodicPull() {
    _pullTimer = Timer.periodic(const Duration(minutes: 1), (_) => _pullOnly());
  }

  void _watchForNewRecords() {
    _recordSub = _scouting.watchAll().listen((records) {
      final unsyncedCount = records.where((r) => !r.synced).length;
      if (unsyncedCount > _lastUnsyncedCount) _pushOnly();
      _lastUnsyncedCount = unsyncedCount;
    });
  }

  void _watchForNewPitRecords() {
    _pitRecordSub = _pitScouting.watchAll().listen((records) {
      final unsyncedCount = records.where((r) => !r.synced).length;
      if (unsyncedCount > _lastUnsyncedPitCount) _pushPitOnly();
      _lastUnsyncedPitCount = unsyncedCount;
    });
  }

  /// Full sync (push + pull records, plus picklists when [_syncPicklists]).
  Future<void> syncNow() async {
    if (state is SyncInProgress) return;
    emit(const SyncInProgress());
    try {
      final detected = await _schedule.detectCurrentEvent();
      await _sync.sync(detected.key, includePicklists: _syncPicklists);
      await _pullAssignments(detected.key);
      emit(const SyncDone());
    } catch (e) {
      emit(SyncError(e.toString()));
    }
  }

  Future<void> _pushOnly() async {
    try {
      await _sync.pushRecords();
    } catch (_) {}
  }

  Future<void> _pushPitOnly() async {
    try {
      await _sync.pushPitRecords();
    } catch (_) {}
  }

  Future<void> _pullOnly() async {
    try {
      final detected = await _schedule.detectCurrentEvent();
      await _sync.pullRecords(detected.key);
      await _sync.pullPitRecords(detected.key);
      if (_syncPicklists) await _sync.pullPicklists();
      await _pullAssignments(detected.key);
    } catch (_) {}
  }

  Future<void> _pullAssignments(String eventKey) async {
    await _assignments.pullProfiles();
    await _assignments.pullForEvent(eventKey);
    await _assignments.pullShiftsForEvent(eventKey);
  }

  @override
  Future<void> close() {
    _pullTimer?.cancel();
    _recordSub?.cancel();
    _pitRecordSub?.cancel();
    return super.close();
  }
}
