part of 'my_matches_cubit.dart';

sealed class MyMatchesState {
  const MyMatchesState();
}

/// No shifts for this scout at the current event (or no current event).
class MyMatchesEmpty extends MyMatchesState {
  const MyMatchesEmpty();
}

class MyMatchesLoaded extends MyMatchesState {
  const MyMatchesLoaded({
    required this.eventKey,
    required this.shifts,
    required this.jobs,
  });

  final String eventKey;
  final List<ScoutShift> shifts;

  /// Every match in the scout's shifts that's on the schedule, in order.
  final List<ScoutJob> jobs;

  List<ScoutJob> get remaining => [
        for (final j in jobs)
          if (!j.done) j,
      ];

  int get doneCount => jobs.length - remaining.length;

  /// True when every scheduled match in the shifts has a record. False when
  /// the schedule isn't out yet, so nothing reads as finished early.
  bool get allDone => jobs.isNotEmpty && remaining.isEmpty;
}
