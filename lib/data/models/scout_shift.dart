import 'package:isar_community/isar.dart';

import 'match_ref.dart';

part 'scout_shift.g.dart';

/// One scout watching one driver station for a run of qualification matches,
/// e.g. Blue 2 for quals 1 to 20. Admins set these in the Manager tab; the
/// team for each match comes from the TBA schedule (see [ScoutJob]).
///
/// Mirrors the Supabase `scout_shifts` table. Pulled replace-all per event,
/// like [PitAssignment].
@collection
class ScoutShift {
  Id id = Isar.autoIncrement;

  /// The Supabase row id.
  @Index(unique: true, replace: true)
  late String uuid;

  @Index()
  late String eventKey;

  @Index()
  late String userId;

  /// A [DriverStation.key], e.g. "blue2".
  late String station;

  /// First and last qualification match of the shift, both included.
  late int firstMatch;
  late int lastMatch;

  late DateTime updatedAt;

  @ignore
  DriverStation? get driverStation => DriverStation.fromKey(station);

  /// True when qualification match [qual] is part of this shift.
  bool covers(int qual) => qual >= firstMatch && qual <= lastMatch;

  /// "Quals 1–20".
  @ignore
  String get rangeLabel => firstMatch == lastMatch
      ? 'Qual $firstMatch'
      : 'Quals $firstMatch–$lastMatch';

  ScoutShift();

  ScoutShift.create({
    required this.uuid,
    required this.eventKey,
    required this.userId,
    required this.station,
    required this.firstMatch,
    required this.lastMatch,
    required this.updatedAt,
  });

  factory ScoutShift.fromSupabase(Map<String, dynamic> row) =>
      ScoutShift.create(
        uuid: row['id'] as String,
        eventKey: row['event_key'] as String,
        userId: row['user_id'] as String,
        station: row['station'] as String,
        firstMatch: (row['first_match'] as num).toInt(),
        lastMatch: (row['last_match'] as num).toInt(),
        updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? '') ??
            DateTime.now(),
      );
}

/// The shift in [existing] that already covers some of quals [first] to
/// [last] at [station], or null if that range is free there. Two scouts on
/// the same slot in the same match would just duplicate work.
ScoutShift? clashingShift(
  Iterable<ScoutShift> existing, {
  required DriverStation station,
  required int first,
  required int last,
}) {
  for (final s in existing) {
    if (s.station == station.key &&
        s.firstMatch <= last &&
        first <= s.lastMatch) {
      return s;
    }
  }
  return null;
}
