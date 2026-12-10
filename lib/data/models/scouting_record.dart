import 'dart:convert';

import 'package:isar_community/isar.dart';

import 'match_ref.dart';

part 'scouting_record.g.dart';

/// One team's performance in one match, as recorded by one scouter.
///
/// The three phase maps ([autoData], [teleopData], [endgameData]) are
/// free-form so the scouting schema can change each season. Isar can't store a
/// `Map`, so they live as JSON strings and are surfaced through typed
/// getters/setters. Analytics later aggregate over the same string keys.
@collection
class ScoutingRecord {
  /// Isar's local primary key.
  Id id = Isar.autoIncrement;

  /// Stable id that survives across devices (Isar's [id] does not). Used by
  /// Supabase sync and QR export so the same record isn't imported twice.
  @Index(unique: true, replace: true)
  late String uuid;

  @Index()
  late int teamNumber;

  @Index()
  late int matchNumber;

  /// TBA comp level ("qm", "sf", "f"). Null on records saved before the level
  /// was stored; those were all quals. Read through [match].
  String? compLevel;

  /// TBA set number: the playoff match number in double elimination ("sf8m1"
  /// is Playoff 8). Null on older records.
  int? setNumber;

  /// Driver station the scout watched, as a [DriverStation.key] ("red1").
  /// Null when the scout didn't pick one.
  String? station;

  late String eventKey;
  late String scouterName;
  late DateTime timestamp;

  /// JSON-encoded phase maps. Read/write via the typed getters below.
  late String autoDataJson;
  late String teleopDataJson;
  late String endgameDataJson;

  late String notes;

  /// False until the record has been pushed to Supabase. The offline sync
  /// queue selects on this, so it's indexed.
  @Index()
  late bool synced;

  /// Supabase `user_id` of the account the record is attributed to. Null
  /// until the record has been pushed (stamped with the pusher's id) or pulled
  /// (copied from the server row). Drives leaderboard XP.
  String? userId;

  @ignore
  Map<String, dynamic> get autoData => _decodeMap(autoDataJson);
  set autoData(Map<String, dynamic> value) => autoDataJson = jsonEncode(value);

  @ignore
  Map<String, dynamic> get teleopData => _decodeMap(teleopDataJson);
  set teleopData(Map<String, dynamic> value) =>
      teleopDataJson = jsonEncode(value);

  @ignore
  Map<String, dynamic> get endgameData => _decodeMap(endgameDataJson);
  set endgameData(Map<String, dynamic> value) =>
      endgameDataJson = jsonEncode(value);

  /// Which match this is, e.g. "Playoff 8". Older records read as quals.
  @ignore
  MatchRef get match => MatchRef.stored(
        compLevel: compLevel,
        setNumber: setNumber,
        matchNumber: matchNumber,
      );

  @ignore
  DriverStation? get driverStation => DriverStation.fromKey(station);

  ScoutingRecord();

  ScoutingRecord.create({
    required this.uuid,
    required this.teamNumber,
    required this.matchNumber,
    this.compLevel,
    this.setNumber,
    this.station,
    required this.eventKey,
    required this.scouterName,
    required this.timestamp,
    Map<String, dynamic> autoData = const {},
    Map<String, dynamic> teleopData = const {},
    Map<String, dynamic> endgameData = const {},
    this.notes = '',
    this.synced = false,
    this.userId,
  })  : autoDataJson = jsonEncode(autoData),
        teleopDataJson = jsonEncode(teleopData),
        endgameDataJson = jsonEncode(endgameData);
}

Map<String, dynamic> _decodeMap(String json) =>
    jsonDecode(json) as Map<String, dynamic>;
