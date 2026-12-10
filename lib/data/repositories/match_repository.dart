import 'package:isar_community/isar.dart';

import '../models/frc_match.dart';
import '../models/tba_match.dart';

/// Reads and writes the [FrcMatch] schedule, cached from TBA so it works
/// offline after first load.
class MatchRepository {
  MatchRepository(this._isar);

  final Isar _isar;

  IsarCollection<FrcMatch> get _matches => _isar.matches;

  /// Upsert from a TBA sync. The composite unique index (replace: true) means
  /// existing matches are updated in place rather than duplicated.
  Future<void> upsertAll(List<FrcMatch> matches) =>
      _isar.writeTxn(() => _matches.putAll(matches));

  Future<List<FrcMatch>> getForEvent(String eventKey) => _matches
      .filter()
      .eventKeyEqualTo(eventKey)
      .sortByMatchType()
      .thenByMatchNumber()
      .findAll();

  Stream<List<FrcMatch>> watchForEvent(String eventKey) => _matches
      .filter()
      .eventKeyEqualTo(eventKey)
      .sortByMatchType()
      .thenByMatchNumber()
      .watch(fireImmediately: true);

  /// Saves [schedule]'s quals for [eventKey] so a scout's match list still
  /// works with no signal. A team key that isn't a plain number (an
  /// offseason B-team) is stored as 0, meaning unknown.
  Future<void> cacheQuals(String eventKey, Iterable<TbaMatch> schedule) {
    int number(String key) => int.tryParse(TbaMatch.displayNumber(key)) ?? 0;
    return upsertAll([
      for (final m in schedule)
        if (m.compLevel == 'qm')
          FrcMatch.create(
            eventKey: eventKey,
            matchType: MatchType.qual,
            matchNumber: m.matchNumber,
            redAlliance: m.redTeams.map(number).toList(),
            blueAlliance: m.blueTeams.map(number).toList(),
          ),
    ]);
  }

  /// The quals saved by [cacheQuals], shaped like the TBA schedule.
  Future<List<TbaMatch>> getCachedQuals(String eventKey) async {
    List<String> keys(List<int> teams) =>
        [for (final t in teams) t == 0 ? 'frc?' : 'frc$t'];
    return [
      for (final m in await getForEvent(eventKey))
        if (m.matchType == MatchType.qual)
          TbaMatch(
            key: '${eventKey}_qm${m.matchNumber}',
            compLevel: 'qm',
            setNumber: 1,
            matchNumber: m.matchNumber,
            redTeams: keys(m.redAlliance),
            blueTeams: keys(m.blueAlliance),
          ),
    ];
  }
}
