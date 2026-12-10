import 'dart:async';

import 'package:barn2scout/data/models/match_ref.dart';
import 'package:barn2scout/data/models/scout_shift.dart';
import 'package:barn2scout/data/models/scouting_record.dart';
import 'package:barn2scout/data/models/tba_match.dart';
import 'package:barn2scout/data/repositories/assignment_repository.dart';
import 'package:barn2scout/data/repositories/match_repository.dart';
import 'package:barn2scout/data/repositories/schedule_repository.dart';
import 'package:barn2scout/data/repositories/scouting_repository.dart';
import 'package:barn2scout/features/management/cubit/my_matches_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAssignments implements AssignmentRepository {
  final shifts = StreamController<List<ScoutShift>>.broadcast();

  @override
  Stream<List<ScoutShift>> watchMyShifts(String eventKey) => shifts.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeSchedule implements ScheduleRepository {
  _FakeSchedule({this.offline = false});
  final bool offline;

  @override
  Future<({String key, EventStatus status})> detectCurrentEvent() async =>
      (key: '2027casvr', status: EventStatus.active);

  @override
  Future<List<TbaMatch>> getMatches(String eventKey) async {
    if (offline) throw Exception('no signal');
    return [_qual(1, ['frc751', 'frc254', 'frc1678'])];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeRecords implements ScoutingRepository {
  final records = StreamController<List<ScoutingRecord>>.broadcast();

  @override
  Stream<List<ScoutingRecord>> watchForEvent(String eventKey) =>
      records.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeMatches implements MatchRepository {
  List<TbaMatch> cached = [];

  @override
  Future<void> cacheQuals(String eventKey, Iterable<TbaMatch> schedule) async =>
      cached = schedule.toList();

  @override
  Future<List<TbaMatch>> getCachedQuals(String eventKey) async => cached;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

TbaMatch _qual(int n, List<String> red) => TbaMatch(
      key: '2027casvr_qm$n',
      compLevel: 'qm',
      setNumber: 1,
      matchNumber: n,
      redTeams: red,
      blueTeams: const ['frc8', 'frc701', 'frc5507'],
    );

final _shift = ScoutShift.create(
  uuid: 's1',
  eventKey: '2027casvr',
  userId: 'u1',
  station: 'red2',
  firstMatch: 1,
  lastMatch: 1,
  updatedAt: DateTime(2027),
);

void main() {
  test('fills the team from the schedule and ticks it off once scouted',
      () async {
    final assignments = _FakeAssignments();
    final records = _FakeRecords();
    final cubit = MyMatchesCubit(
        assignments, _FakeSchedule(), records, _FakeMatches());
    addTearDown(cubit.close);

    await cubit.init();
    assignments.shifts.add([_shift]);
    records.records.add(const []);
    await pumpEventQueue();

    final loaded = cubit.state as MyMatchesLoaded;
    expect(loaded.remaining.single.teamNumber, 254);
    expect(loaded.remaining.single.station, DriverStation.red2);

    records.records.add([
      ScoutingRecord.create(
        uuid: 'r1',
        teamNumber: 254,
        matchNumber: 1,
        compLevel: 'qm',
        setNumber: 1,
        eventKey: '2027casvr',
        scouterName: 'Lucas',
        timestamp: DateTime(2027),
      ),
    ]);
    await pumpEventQueue();

    expect((cubit.state as MyMatchesLoaded).allDone, isTrue);
  });

  test('uses the saved schedule when TBA cannot be reached', () async {
    final assignments = _FakeAssignments();
    final records = _FakeRecords();
    final matches = _FakeMatches()
      ..cached = [_qual(1, ['frc751', 'frc973', 'frc1678'])];
    final cubit = MyMatchesCubit(
        assignments, _FakeSchedule(offline: true), records, matches);
    addTearDown(cubit.close);

    await cubit.init();
    assignments.shifts.add([_shift]);
    records.records.add(const []);
    await pumpEventQueue();

    expect((cubit.state as MyMatchesLoaded).remaining.single.teamNumber, 973);
  });

  test('a scout with no shifts sees nothing', () async {
    final assignments = _FakeAssignments();
    final records = _FakeRecords();
    final cubit = MyMatchesCubit(
        assignments, _FakeSchedule(), records, _FakeMatches());
    addTearDown(cubit.close);

    await cubit.init();
    assignments.shifts.add(const []);
    await pumpEventQueue();

    expect(cubit.state, isA<MyMatchesEmpty>());
  });
}
