import 'package:barn2scout/data/models/match_ref.dart';
import 'package:barn2scout/data/models/scout_job.dart';
import 'package:barn2scout/data/models/scout_shift.dart';
import 'package:barn2scout/data/models/scouting_record.dart';
import 'package:barn2scout/data/models/tba_match.dart';
import 'package:flutter_test/flutter_test.dart';

ScoutShift _shift(DriverStation station, int first, int last,
        {String user = 'u1'}) =>
    ScoutShift.create(
      uuid: '$user-${station.key}-$first',
      eventKey: '2027casvr',
      userId: user,
      station: station.key,
      firstMatch: first,
      lastMatch: last,
      updatedAt: DateTime(2027),
    );

TbaMatch _qual(int n, List<String> red, List<String> blue) => TbaMatch(
      key: '2027casvr_qm$n',
      compLevel: 'qm',
      setNumber: 1,
      matchNumber: n,
      redTeams: red,
      blueTeams: blue,
    );

ScoutingRecord _record(int team, MatchRef match) => ScoutingRecord.create(
      uuid: '$team-${match.label}',
      teamNumber: team,
      matchNumber: match.matchNumber,
      compLevel: match.compLevel,
      setNumber: match.setNumber,
      eventKey: '2027casvr',
      scouterName: 'Lucas',
      timestamp: DateTime(2027),
    );

final _schedule = [
  _qual(1, ['frc751', 'frc254', 'frc1678'], ['frc8', 'frc701', 'frc5507']),
  _qual(2, ['frc100', 'frc200', 'frc300'], ['frc400', 'frc254B', 'frc600']),
  _qual(3, ['frc11', 'frc22', 'frc33'], ['frc44', 'frc55', 'frc66']),
  // Playoffs never count toward a qual shift.
  TbaMatch(
    key: '2027casvr_sf1m1',
    compLevel: 'sf',
    setNumber: 1,
    matchNumber: 1,
    redTeams: const ['frc1', 'frc2', 'frc3'],
    blueTeams: const ['frc4', 'frc5', 'frc6'],
  ),
];

void main() {
  group('jobsForShifts', () {
    test('takes the team in the shift slot from the schedule', () {
      final jobs = jobsForShifts(
        shifts: [_shift(DriverStation.blue2, 1, 3)],
        schedule: _schedule,
        records: const [],
      );

      expect(jobs.map((j) => j.match.label), ['Qual 1', 'Qual 2', 'Qual 3']);
      expect(jobs.map((j) => j.teamNumber), [701, null, 55]);
      expect(jobs.every((j) => j.station == DriverStation.blue2), isTrue);
    });

    test('skips quals that are not on the schedule yet', () {
      final jobs = jobsForShifts(
        shifts: [_shift(DriverStation.red1, 2, 80)],
        schedule: _schedule,
        records: const [],
      );

      expect(jobs.map((j) => j.match.matchNumber), [2, 3]);
    });

    test('a qual record marks the job done, a playoff record does not', () {
      final jobs = jobsForShifts(
        shifts: [_shift(DriverStation.red1, 1, 1)],
        schedule: _schedule,
        records: [
          _record(751, MatchRef.of(MatchLevel.playoff, 1)),
        ],
      );
      expect(jobs.single.done, isFalse);

      final done = jobsForShifts(
        shifts: [_shift(DriverStation.red1, 1, 1)],
        schedule: _schedule,
        records: [_record(751, MatchRef.of(MatchLevel.qual, 1))],
      );
      expect(done.single.done, isTrue);
    });

    test('a record saved before levels were stored still counts', () {
      final legacy = ScoutingRecord.create(
        uuid: 'old',
        teamNumber: 751,
        matchNumber: 1,
        eventKey: '2027casvr',
        scouterName: 'Lucas',
        timestamp: DateTime(2027),
      );
      final jobs = jobsForShifts(
        shifts: [_shift(DriverStation.red1, 1, 1)],
        schedule: _schedule,
        records: [legacy],
      );
      expect(jobs.single.done, isTrue);
    });

    test('two shifts come back in match order', () {
      final jobs = jobsForShifts(
        shifts: [
          _shift(DriverStation.red3, 2, 3),
          _shift(DriverStation.blue1, 1, 2),
        ],
        schedule: _schedule,
        records: const [],
      );
      expect(
        jobs.map((j) => '${j.match.label} ${j.station.label}'),
        ['Qual 1 Blue 1', 'Qual 2 Red 3', 'Qual 2 Blue 1', 'Qual 3 Red 3'],
      );
    });
  });

  group('clashingShift', () {
    final existing = [_shift(DriverStation.blue2, 10, 20)];

    test('an overlapping range on the same station clashes', () {
      expect(
        clashingShift(existing,
            station: DriverStation.blue2, first: 20, last: 30),
        isNotNull,
      );
    });

    test('the next range on the same station is free', () {
      expect(
        clashingShift(existing,
            station: DriverStation.blue2, first: 21, last: 30),
        isNull,
      );
    });

    test('the same range on another station is free', () {
      expect(
        clashingShift(existing,
            station: DriverStation.blue3, first: 10, last: 20),
        isNull,
      );
    });
  });
}
