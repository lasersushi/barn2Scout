import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/match_ref.dart';
import '../../../data/models/scout_shift.dart';
import '../../../data/repositories/assignment_repository.dart';

/// The match scouting shifts at one event, for the admin screen that hands
/// them out. The state is the event's shifts, sorted by first match.
class MatchShiftsCubit extends Cubit<List<ScoutShift>> {
  MatchShiftsCubit(this._assignments, {required this.eventKey})
    : super(const []) {
    _sub = _assignments.watchShiftsForEvent(eventKey).listen((shifts) {
      if (!isClosed) emit(shifts);
    });
  }

  final AssignmentRepository _assignments;
  final String eventKey;
  StreamSubscription<List<ScoutShift>>? _sub;

  /// Gives [userId] [station] for quals [first] to [last]. Returns an error
  /// message for the screen, or null when it was saved.
  Future<String?> add({
    required String userId,
    required DriverStation station,
    required int first,
    required int last,
  }) async {
    if (first < 1) return 'The first match has to be 1 or more.';
    if (last < first) return 'The last match has to come after the first.';
    final clash = clashingShift(
      state,
      station: station,
      first: first,
      last: last,
    );
    if (clash != null) {
      return '${station.label} already has a scout for ${clash.rangeLabel}.';
    }
    try {
      await _assignments.addShift(
        eventKey: eventKey,
        userId: userId,
        station: station,
        first: first,
        last: last,
      );
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> remove(ScoutShift shift) async {
    try {
      await _assignments.deleteShift(shift);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
