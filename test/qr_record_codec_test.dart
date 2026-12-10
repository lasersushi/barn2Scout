import 'dart:convert';

import 'package:barn2scout/core/utils/qr_record_codec.dart';
import 'package:barn2scout/data/models/match_ref.dart';
import 'package:barn2scout/data/models/scouting_record.dart';
import 'package:flutter_test/flutter_test.dart';

ScoutingRecord _record({MatchRef? match, DriverStation? station}) =>
    ScoutingRecord.create(
      uuid: 'abc',
      teamNumber: 751,
      matchNumber: match?.matchNumber ?? 4,
      compLevel: match?.compLevel,
      setNumber: match?.setNumber,
      station: station?.key,
      eventKey: '2027casvr',
      scouterName: 'Lucas',
      timestamp: DateTime.fromMillisecondsSinceEpoch(1800000000000),
      autoData: const {'auto_rating': 3},
      notes: 'fast',
    );

void main() {
  test('a playoff record keeps its level and station through a QR code', () {
    final original = _record(
      match: MatchRef.of(MatchLevel.playoff, 8),
      station: DriverStation.blue2,
    );

    final decoded = QrRecordCodec.decode(QrRecordCodec.encode(original));

    expect(decoded.match, MatchRef.of(MatchLevel.playoff, 8));
    expect(decoded.driverStation, DriverStation.blue2);
    expect(decoded.autoData, {'auto_rating': 3});
    expect(decoded.synced, isFalse);
  });

  test('new codes are v2 and leave out level keys that are null', () {
    final payload =
        jsonDecode(QrRecordCodec.encode(_record())) as Map<String, dynamic>;

    expect(payload['v'], 2);
    expect(payload.containsKey('lvl'), isFalse);
    expect(payload.containsKey('st'), isFalse);
  });

  test('a v1 code from an older app still decodes, as a qual', () {
    final v1 = jsonEncode({
      'v': 1,
      'uuid': 'old',
      'team': 254,
      'match': 2,
      'event': '2026cacac',
      'scouter': 'Ava',
      'ts': 1775000000000,
      'auto': {'auto_rating': 4},
      'teleop': {},
      'eg': {},
      'notes': '',
    });

    final decoded = QrRecordCodec.decodeAny(v1);

    expect(decoded, isA<MatchQrPayload>());
    final record = (decoded as MatchQrPayload).record;
    expect(record.compLevel, isNull);
    expect(record.match.label, 'Qual 2');
    expect(record.driverStation, isNull);
  });

  test('an unknown level or station is dropped instead of saved', () {
    final raw = jsonEncode({
      'v': 2,
      'uuid': 'x',
      'team': 751,
      'match': 1,
      'lvl': 'zz',
      'set': 'three',
      'st': 'green7',
      'event': '2027casvr',
      'scouter': 'Lucas',
      'ts': 1800000000000,
    });

    final record = QrRecordCodec.decode(raw);

    expect(record.compLevel, isNull);
    expect(record.setNumber, isNull);
    expect(record.station, isNull);
  });
}
