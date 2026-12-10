import 'package:barn2scout/data/models/match_prediction.dart';
import 'package:barn2scout/data/models/rating_model.dart';
import 'package:barn2scout/data/models/tba_match.dart';
import 'package:barn2scout/data/models/team_rating.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/backtest_fixtures.dart';

/// A TBA `/matches/simple` row the way TBA sends a playoff match that is on
/// the schedule but not played yet: scores of -1, no winner, no actual time,
/// and (before the bracket fills in) no team keys.
Map<String, dynamic> _unplayedPlayoff({
  required String compLevel,
  required int set,
  required int match,
  List<String> red = const [],
  List<String> blue = const [],
}) =>
    {
      'key': '2027test_$compLevel${set}m$match',
      'comp_level': compLevel,
      'set_number': set,
      'match_number': match,
      'winning_alliance': '',
      'time': null,
      'predicted_time': null,
      'actual_time': null,
      'alliances': {
        'red': {'team_keys': red, 'score': -1},
        'blue': {'team_keys': blue, 'score': -1},
      },
    };

EventRatings _ratings(Map<String, double> points) => EventRatings(
      teams: const <int, TeamRating>{},
      model: RatingModel(
        expectedPoints: points,
        meanTeamPoints: points.isEmpty
            ? 0
            : points.values.reduce((a, b) => a + b) / points.length,
        marginSigma: 40,
      ),
    );

void main() {
  group('TbaMatch.fromJson in playoffs', () {
    test('parses a playoff match whose alliances are not decided yet', () {
      final m = TbaMatch.fromJson(
          _unplayedPlayoff(compLevel: 'sf', set: 13, match: 1));

      expect(m.redTeams, isEmpty);
      expect(m.blueTeams, isEmpty);
      expect(m.isPlayed, isFalse);
      expect(m.label, 'Semi 13-1');
      expect(m.nexusLabel, 'Playoff 13');
      expect(m.containsTeam('frc751'), isFalse);
    });

    test('a -1 score with no actual time is not played', () {
      final m = TbaMatch.fromJson(_unplayedPlayoff(
        compLevel: 'f',
        set: 1,
        match: 2,
        red: const ['frc751', 'frc254', 'frc1678'],
        blue: const ['frc8', 'frc701', 'frc5507'],
      ));

      expect(m.isPlayed, isFalse);
      expect(m.label, 'Final 2');
      expect(m.nexusLabel, 'Final 2');
      expect(m.allianceFor('frc751'), 'red');
    });

    test('playoffs sort after every qual', () {
      final matches = [
        TbaMatch.fromJson(_unplayedPlayoff(compLevel: 'f', set: 1, match: 1)),
        TbaMatch.fromJson(_unplayedPlayoff(compLevel: 'sf', set: 2, match: 1)),
        TbaMatch.fromJson(_unplayedPlayoff(compLevel: 'sf', set: 1, match: 1)),
        TbaMatch(
          key: '2027test_qm80',
          compLevel: 'qm',
          setNumber: 1,
          matchNumber: 80,
          redTeams: const [],
          blueTeams: const [],
        ),
      ]..sort((a, b) => a.sortKey.compareTo(b.sortKey));

      expect(matches.map((m) => m.label),
          ['Qual 80', 'Semi 1-1', 'Semi 2-1', 'Final 1']);
    });
  });

  group('MatchPrediction in playoffs', () {
    test('an undecided playoff match has no prediction to show', () {
      final m = TbaMatch.fromJson(
          _unplayedPlayoff(compLevel: 'sf', set: 9, match: 1));
      final p =
          MatchPrediction.compute(m, _ratings({'frc751': 40, 'frc254': 60}));

      expect(p.hasData, isFalse);
      expect(p.redWinPct, inInclusiveRange(0.0, 1.0));
    });

    test('a decided playoff match gets a prediction', () {
      final m = TbaMatch.fromJson(_unplayedPlayoff(
        compLevel: 'sf',
        set: 4,
        match: 1,
        red: const ['frc254'],
        blue: const ['frc751'],
      ));
      final p =
          MatchPrediction.compute(m, _ratings({'frc751': 40, 'frc254': 60}));

      expect(p.hasData, isTrue);
      expect(p.redWinPct, greaterThan(0.5));
    });
  });

  test('real 2026 Contra Costa playoffs parse with Nexus-style labels', () {
    final event = BacktestEvent.loadAll()
        .firstWhere((e) => e.key == '2026cacac');
    final playoffs =
        event.matches.where((m) => m.compLevel != 'qm').toList();

    expect(playoffs, isNotEmpty);
    for (final m in playoffs) {
      expect(m.nexusLabel, isNotNull, reason: m.key);
      expect(m.redTeams, hasLength(3), reason: m.key);
      expect(m.blueTeams, hasLength(3), reason: m.key);
    }
  });
}
