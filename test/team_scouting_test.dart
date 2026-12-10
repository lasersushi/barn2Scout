import 'package:barn2scout/data/models/pit_scouting_record.dart';
import 'package:barn2scout/data/models/scouting_record.dart';
import 'package:barn2scout/data/repositories/pit_scouting_repository.dart';
import 'package:barn2scout/data/repositories/scouting_repository.dart';
import 'package:barn2scout/features/scouting/config/answer_labels.dart';
import 'package:barn2scout/features/scouting/config/field_config.dart';
import 'package:barn2scout/features/teams/cubit/team_scouting_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

const _config = [
  FieldConfig(
    key: 'pit_drivetrain',
    label: 'Drivetrain',
    phase: ScoutPhase.auto,
    type: FieldType.choice,
    options: ['Swerve', 'Tank'],
  ),
  FieldConfig(
    key: 'pit_auto_score',
    label: 'Can score in auto',
    phase: ScoutPhase.auto,
    type: FieldType.toggle,
  ),
  FieldConfig(
    key: 'pit_weight',
    label: 'Weight (lbs)',
    phase: ScoutPhase.auto,
    type: FieldType.number,
  ),
];

class _FakeRecords implements ScoutingRepository {
  _FakeRecords(this.records);
  final List<ScoutingRecord> records;

  @override
  Future<List<ScoutingRecord>> getForTeam(int teamNumber) async => [
    for (final r in records)
      if (r.teamNumber == teamNumber) r,
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakePits implements PitScoutingRepository {
  _FakePits(this.records);
  final List<PitScoutingRecord> records;

  @override
  Future<List<PitScoutingRecord>> getForTeam(int teamNumber) async => [
    for (final r in records)
      if (r.teamNumber == teamNumber) r,
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

ScoutingRecord _match(String event, int match, DateTime at) =>
    ScoutingRecord.create(
      uuid: '$event-$match',
      teamNumber: 254,
      matchNumber: match,
      eventKey: event,
      scouterName: 'Ava',
      timestamp: at,
    );

void main() {
  group('answersFrom', () {
    test('uses the form labels, in form order, and reads yes/no', () {
      final answers = answersFrom({
        'pit_weight': 118.0,
        'pit_drivetrain': 'Swerve',
        'pit_auto_score': true,
      }, _config);

      expect(answers, [
        (label: 'Drivetrain', value: 'Swerve'),
        (label: 'Can score in auto', value: 'Yes'),
        (label: 'Weight (lbs)', value: '118'),
      ]);
    });

    test('keeps answers to questions the form no longer asks', () {
      final answers = answersFrom({
        'pit_trench': false,
        'pit_drivetrain': 'Tank',
      }, _config);

      expect(answers.last, (label: 'pit_trench', value: 'No'));
    });

    test('leaves out blank answers', () {
      expect(
        answersFrom({'pit_drivetrain': '  ', 'pit_weight': null}, _config),
        isEmpty,
      );
    });
  });

  test('groups a team\'s records by event, newest event first', () async {
    final cubit = TeamScoutingCubit(
      _FakeRecords([
        _match('2026cacac', 3, DateTime(2026, 4, 3)),
        _match('2026casnf', 12, DateTime(2026, 10, 18)),
        _match('2026cacac', 9, DateTime(2026, 4, 4)),
      ]),
      _FakePits([
        PitScoutingRecord.create(
          uuid: 'p1',
          teamNumber: 254,
          eventKey: '2026cacac',
          scouterName: 'Ben',
          timestamp: DateTime(2026, 4, 2),
          pitData: const {'pit_drivetrain': 'Swerve'},
        ),
      ]),
      team: 254,
    );
    addTearDown(cubit.close);

    await cubit.load();

    final state = cubit.state as TeamScoutingLoaded;
    expect(state.eventKeys, ['2026casnf', '2026cacac']);
    expect(state.matchesAt('2026cacac'), hasLength(2));
    expect(state.pitsAt('2026cacac'), hasLength(1));
    expect(state.pitsAt('2026casnf'), isEmpty);
  });
}
