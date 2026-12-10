import 'package:barn2scout/data/models/match_ref.dart';
import 'package:barn2scout/data/models/scouting_record.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MatchRef.of', () {
    test('a qual is qm set 1', () {
      final m = MatchRef.of(MatchLevel.qual, 12);
      expect(m, const MatchRef(compLevel: 'qm', setNumber: 1, matchNumber: 12));
      expect(m.label, 'Qual 12');
      expect(m.tbaKey('2027casvr'), '2027casvr_qm12');
    });

    test('a playoff number is the sf set, like TBA and Nexus', () {
      final m = MatchRef.of(MatchLevel.playoff, 8);
      expect(m, const MatchRef(compLevel: 'sf', setNumber: 8, matchNumber: 1));
      expect(m.label, 'Playoff 8');
      expect(m.tbaKey('2027casvr'), '2027casvr_sf8m1');
    });

    test('a final number is the match in f set 1', () {
      final m = MatchRef.of(MatchLevel.finals, 2);
      expect(m, const MatchRef(compLevel: 'f', setNumber: 1, matchNumber: 2));
      expect(m.label, 'Final 2');
      expect(m.tbaKey('2027casvr'), '2027casvr_f1m2');
    });

    test('round-trips through level and displayNumber', () {
      for (final level in MatchLevel.values) {
        final m = MatchRef.of(level, 3);
        expect(m.level, level);
        expect(m.displayNumber, 3);
      }
    });
  });

  test('Qual 2 and Playoff 2 are different matches', () {
    expect(MatchRef.of(MatchLevel.qual, 2),
        isNot(MatchRef.of(MatchLevel.playoff, 2)));
  });

  test('older bracket formats keep TBA-style labels', () {
    const m = MatchRef(compLevel: 'sf', setNumber: 2, matchNumber: 3);
    expect(m.level, isNull);
    expect(m.label, 'Semi 2-3');
  });

  test('a record saved before levels were stored reads as a qual', () {
    final r = ScoutingRecord.create(
      uuid: 'u',
      teamNumber: 751,
      matchNumber: 7,
      eventKey: '2026cacac',
      scouterName: 'Lucas',
      timestamp: DateTime(2026),
    );
    expect(r.match.label, 'Qual 7');
    expect(r.driverStation, isNull);
  });

  test('DriverStation keys and slots', () {
    expect(DriverStation.fromKey('blue2'), DriverStation.blue2);
    expect(DriverStation.fromKey('nope'), isNull);
    expect(DriverStation.red3.isRed, isTrue);
    expect(DriverStation.blue1.isRed, isFalse);
    expect(DriverStation.blue3.slot, 2);
  });
}
