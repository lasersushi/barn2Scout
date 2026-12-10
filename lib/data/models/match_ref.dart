/// Which kind of match a scouting record is for, as a scout picks it.
///
/// FRC playoffs have been double elimination since 2023: TBA stores each
/// playoff match as its own `sf` set ("sf8m1") and the finals as one `f` set
/// ("f1m2"). Nexus and the field display call those "Playoff 8" and
/// "Final 2", so scouts only ever need a level and one number.
enum MatchLevel {
  qual('qm', 'Qual'),
  playoff('sf', 'Playoff'),
  finals('f', 'Final');

  const MatchLevel(this.compLevel, this.label);

  /// TBA's `comp_level` for this level.
  final String compLevel;

  /// What scouts see, e.g. "Playoff".
  final String label;
}

/// One match at an event, identified the way TBA does: comp level, set number
/// and match number. [MatchRef.of] builds one from what a scout types.
class MatchRef {
  const MatchRef({
    required this.compLevel,
    required this.setNumber,
    required this.matchNumber,
  });

  /// From a level and the one number a scout types: "Qual 12" is qm set 1
  /// match 12, "Playoff 8" is sf set 8 match 1, "Final 2" is f set 1 match 2.
  factory MatchRef.of(MatchLevel level, int number) => switch (level) {
        MatchLevel.qual =>
          MatchRef(compLevel: 'qm', setNumber: 1, matchNumber: number),
        MatchLevel.playoff =>
          MatchRef(compLevel: 'sf', setNumber: number, matchNumber: 1),
        MatchLevel.finals =>
          MatchRef(compLevel: 'f', setNumber: 1, matchNumber: number),
      };

  /// Records saved before the level was stored have no [compLevel]; they were
  /// all entered as quals, so null reads as a qual.
  factory MatchRef.stored({
    String? compLevel,
    int? setNumber,
    required int matchNumber,
  }) =>
      MatchRef(
        compLevel: compLevel ?? 'qm',
        setNumber: setNumber ?? 1,
        matchNumber: matchNumber,
      );

  final String compLevel; // "qm" | "ef" | "qf" | "sf" | "f"
  final int setNumber;
  final int matchNumber;

  /// The level a scout would pick for this match, or null for older bracket
  /// formats (quarterfinals, octofinals, best-of-three semis).
  MatchLevel? get level => switch (compLevel) {
        'qm' => MatchLevel.qual,
        'sf' when matchNumber == 1 => MatchLevel.playoff,
        'f' => MatchLevel.finals,
        _ => null,
      };

  /// The one number a scout types for this match. Only meaningful when
  /// [level] isn't null.
  int get displayNumber => compLevel == 'sf' ? setNumber : matchNumber;

  /// "Qual 12", "Playoff 8", "Final 2". Older bracket formats fall back to
  /// TBA-style labels like "Semi 2-1".
  String get label {
    final l = level;
    if (l != null) return '${l.label} $displayNumber';
    return switch (compLevel) {
      'ef' => 'Octo $setNumber-$matchNumber',
      'qf' => 'Quarter $setNumber-$matchNumber',
      'sf' => 'Semi $setNumber-$matchNumber',
      _ => '$compLevel $setNumber-$matchNumber',
    };
  }

  /// TBA's match key at [eventKey], e.g. "2027casvr_sf8m1".
  String tbaKey(String eventKey) => compLevel == 'qm'
      ? '${eventKey}_qm$matchNumber'
      : '${eventKey}_$compLevel${setNumber}m$matchNumber';

  @override
  bool operator ==(Object other) =>
      other is MatchRef &&
      other.compLevel == compLevel &&
      other.setNumber == setNumber &&
      other.matchNumber == matchNumber;

  @override
  int get hashCode => Object.hash(compLevel, setNumber, matchNumber);

  @override
  String toString() => label;
}

/// The six driver station slots. [key] is what's stored ("red1").
enum DriverStation {
  red1('red1', 'Red 1'),
  red2('red2', 'Red 2'),
  red3('red3', 'Red 3'),
  blue1('blue1', 'Blue 1'),
  blue2('blue2', 'Blue 2'),
  blue3('blue3', 'Blue 3');

  const DriverStation(this.key, this.label);

  final String key;
  final String label;

  bool get isRed => index < 3;

  /// 0, 1 or 2: this slot's position in its alliance's team list.
  int get slot => index % 3;

  static DriverStation? fromKey(String? key) {
    for (final s in values) {
      if (s.key == key) return s;
    }
    return null;
  }
}
