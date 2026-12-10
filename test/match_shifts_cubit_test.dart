import 'dart:async';

import 'package:barn2scout/data/models/match_ref.dart';
import 'package:barn2scout/data/models/scout_shift.dart';
import 'package:barn2scout/data/repositories/assignment_repository.dart';
import 'package:barn2scout/features/management/cubit/match_shifts_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAssignments implements AssignmentRepository {
  final shifts = StreamController<List<ScoutShift>>.broadcast();
  final added = <(String, DriverStation, int, int)>[];

  @override
  Stream<List<ScoutShift>> watchShiftsForEvent(String eventKey) =>
      shifts.stream;

  @override
  Future<void> addShift({
    required String eventKey,
    required String userId,
    required DriverStation station,
    required int first,
    required int last,
  }) async => added.add((userId, station, first, last));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late _FakeAssignments repo;
  late MatchShiftsCubit cubit;

  setUp(() async {
    repo = _FakeAssignments();
    cubit = MatchShiftsCubit(repo, eventKey: '2027casvr');
    repo.shifts.add([
      ScoutShift.create(
        uuid: 's1',
        eventKey: '2027casvr',
        userId: 'ava',
        station: 'blue2',
        firstMatch: 1,
        lastMatch: 20,
        updatedAt: DateTime(2027),
      ),
    ]);
    await pumpEventQueue();
  });

  tearDown(() => cubit.close());

  test('saves a shift that fits', () async {
    final error = await cubit.add(
      userId: 'ben',
      station: DriverStation.blue2,
      first: 21,
      last: 40,
    );

    expect(error, isNull);
    expect(repo.added, [('ben', DriverStation.blue2, 21, 40)]);
  });

  test('refuses a second scout on the same slot and match', () async {
    final error = await cubit.add(
      userId: 'ben',
      station: DriverStation.blue2,
      first: 15,
      last: 30,
    );

    expect(error, 'Blue 2 already has a scout for Quals 1–20.');
    expect(repo.added, isEmpty);
  });

  test('refuses a backwards range', () async {
    final error = await cubit.add(
      userId: 'ben',
      station: DriverStation.red1,
      first: 30,
      last: 10,
    );

    expect(error, isNotNull);
    expect(repo.added, isEmpty);
  });
}
