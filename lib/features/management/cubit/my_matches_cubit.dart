import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/scout_job.dart';
import '../../../data/models/scout_shift.dart';
import '../../../data/models/scouting_record.dart';
import '../../../data/models/tba_match.dart';
import '../../../data/repositories/assignment_repository.dart';
import '../../../data/repositories/match_repository.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../data/repositories/scouting_repository.dart';

part 'my_matches_state.dart';

/// The signed-in scout's match scouting shifts at the current event, turned
/// into a list of matches with the team for each one already filled in.
class MyMatchesCubit extends Cubit<MyMatchesState> {
  MyMatchesCubit(
    this._assignments,
    this._schedule,
    this._records,
    this._matches,
  ) : super(const MyMatchesEmpty());

  final AssignmentRepository _assignments;
  final ScheduleRepository _schedule;
  final ScoutingRepository _records;
  final MatchRepository _matches;

  StreamSubscription<List<ScoutShift>>? _shiftSub;
  StreamSubscription<List<ScoutingRecord>>? _recordSub;

  String _eventKey = '';
  List<TbaMatch> _quals = const [];
  List<ScoutShift> _shifts = const [];
  List<ScoutingRecord> _scouted = const [];

  Future<void> init() async {
    try {
      final detected = await _schedule.detectCurrentEvent();
      if (detected.status == EventStatus.past) {
        emit(const MyMatchesEmpty());
        return;
      }
      _eventKey = detected.key;
      _quals = await _loadQuals(_eventKey);

      await _shiftSub?.cancel();
      await _recordSub?.cancel();

      _shiftSub = _assignments.watchMyShifts(_eventKey).listen((shifts) {
        _shifts = shifts;
        _emit();
      });
      _recordSub = _records.watchForEvent(_eventKey).listen((records) {
        _scouted = records;
        _emit();
      });
    } catch (_) {
      emit(const MyMatchesEmpty());
    }
  }

  /// TBA's schedule when it can be reached (saved for later), otherwise the
  /// last saved copy, so the list still works with no signal in the stands.
  Future<List<TbaMatch>> _loadQuals(String eventKey) async {
    try {
      final schedule = await _schedule.getMatches(eventKey);
      await _matches.cacheQuals(eventKey, schedule);
      return schedule;
    } catch (_) {
      return _matches.getCachedQuals(eventKey);
    }
  }

  void _emit() {
    if (isClosed) return;
    if (_shifts.isEmpty) {
      emit(const MyMatchesEmpty());
      return;
    }
    emit(MyMatchesLoaded(
      eventKey: _eventKey,
      shifts: _shifts,
      jobs: jobsForShifts(
        shifts: _shifts,
        schedule: _quals,
        records: _scouted,
      ),
    ));
  }

  @override
  Future<void> close() async {
    await _shiftSub?.cancel();
    await _recordSub?.cancel();
    return super.close();
  }
}
