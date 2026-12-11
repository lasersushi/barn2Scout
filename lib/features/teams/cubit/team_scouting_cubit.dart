import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/pit_scouting_record.dart';
import '../../../data/models/scouting_record.dart';
import '../../../data/repositories/pit_scouting_repository.dart';
import '../../../data/repositories/scouting_repository.dart';

/// Everything our scouts saved about one team: pit records and match
/// records, newest first. Display only: this never feeds rankings,
/// predictions or the picklist, which stay TBA-only.
class TeamScoutingCubit extends Cubit<TeamScoutingState> {
  TeamScoutingCubit(this._records, this._pitRecords, {required this.team})
    : super(const TeamScoutingLoading());

  final ScoutingRepository _records;
  final PitScoutingRepository _pitRecords;
  final int team;

  Future<void> load() async {
    emit(const TeamScoutingLoading());
    try {
      final results = await Future.wait([
        _records.getForTeam(team),
        _pitRecords.getForTeam(team),
      ]);
      if (isClosed) return;
      emit(
        TeamScoutingLoaded(
          matches: results[0] as List<ScoutingRecord>,
          pits: results[1] as List<PitScoutingRecord>,
        ),
      );
    } catch (e) {
      if (!isClosed) emit(TeamScoutingError(e.toString()));
    }
  }
}

sealed class TeamScoutingState {
  const TeamScoutingState();
}

class TeamScoutingLoading extends TeamScoutingState {
  const TeamScoutingLoading();
}

class TeamScoutingError extends TeamScoutingState {
  const TeamScoutingError(this.message);
  final String message;
}

class TeamScoutingLoaded extends TeamScoutingState {
  const TeamScoutingLoaded({required this.matches, required this.pits});

  /// Match records, newest first.
  final List<ScoutingRecord> matches;

  /// Pit records, newest first.
  final List<PitScoutingRecord> pits;

  bool get isEmpty => matches.isEmpty && pits.isEmpty;

  /// Event keys with any record, newest event first.
  List<String> get eventKeys {
    final saved = [
      for (final r in pits) (event: r.eventKey, at: r.timestamp),
      for (final r in matches) (event: r.eventKey, at: r.timestamp),
    ]..sort((a, b) => b.at.compareTo(a.at));
    final seen = <String>{};
    return [
      for (final r in saved)
        if (seen.add(r.event)) r.event,
    ];
  }

  List<ScoutingRecord> matchesAt(String eventKey) => [
    for (final r in matches)
      if (r.eventKey == eventKey) r,
  ];

  List<PitScoutingRecord> pitsAt(String eventKey) => [
    for (final r in pits)
      if (r.eventKey == eventKey) r,
  ];
}
