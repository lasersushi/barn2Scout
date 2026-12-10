import 'match_ref.dart';
import 'scout_shift.dart';
import 'scouting_record.dart';
import 'tba_match.dart';

/// One match a scout is on the hook for: which match, which slot, and the
/// team in that slot according to the TBA schedule.
class ScoutJob {
  const ScoutJob({
    required this.match,
    required this.station,
    required this.teamNumber,
    required this.done,
  });

  final MatchRef match;
  final DriverStation station;

  /// Null when the schedule has no team in that slot, or the team key isn't
  /// a plain number (an offseason B-team like "frc254B").
  final int? teamNumber;

  /// True once a match record exists for this team in this qual.
  final bool done;
}

/// Every qual covered by [shifts], in match order, with the team for each
/// slot taken from [schedule] and marked done against [records].
///
/// Quals that aren't on [schedule] yet are left out: there's no team to show.
List<ScoutJob> jobsForShifts({
  required Iterable<ScoutShift> shifts,
  required Iterable<TbaMatch> schedule,
  required Iterable<ScoutingRecord> records,
}) {
  final quals = {
    for (final m in schedule)
      if (m.compLevel == 'qm') m.matchNumber: m,
  };

  // (qual, team) pairs that already have a record. Records saved before the
  // match level was stored have a null level and were all quals.
  final scouted = {
    for (final r in records)
      if (r.compLevel == null || r.compLevel == 'qm')
        (r.matchNumber, r.teamNumber),
  };

  final jobs = <ScoutJob>[];
  for (final shift in shifts) {
    final station = shift.driverStation;
    if (station == null) continue;
    for (var n = shift.firstMatch; n <= shift.lastMatch; n++) {
      final match = quals[n];
      if (match == null) continue;
      final team = teamAt(match, station);
      jobs.add(ScoutJob(
        match: MatchRef.of(MatchLevel.qual, n),
        station: station,
        teamNumber: team,
        done: team != null && scouted.contains((n, team)),
      ));
    }
  }
  jobs.sort((a, b) {
    final byMatch = a.match.matchNumber.compareTo(b.match.matchNumber);
    return byMatch != 0 ? byMatch : a.station.index.compareTo(b.station.index);
  });
  return jobs;
}

/// The team number in [station]'s slot of [match], or null if there isn't
/// one or it isn't a plain number.
int? teamAt(TbaMatch match, DriverStation station) {
  final teams = station.isRed ? match.redTeams : match.blueTeams;
  if (station.slot >= teams.length) return null;
  return int.tryParse(TbaMatch.displayNumber(teams[station.slot]));
}
