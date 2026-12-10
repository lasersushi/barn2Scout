import 'field_config.dart';

/// One answer from a saved record, ready to show: the question's label and
/// the answer as text.
typedef Answer = ({String label, String value});

/// Turns a record's stored [data] into readable answers, using [config] for
/// labels and order. Keys the current config no longer has (answers to last
/// season's questions) come after, under their raw key, so nothing a scout
/// wrote is hidden. Empty answers are left out.
List<Answer> answersFrom(Map<String, dynamic> data, List<FieldConfig> config) {
  String? text(Object? v) => switch (v) {
    null => null,
    bool b => b ? 'Yes' : 'No',
    String s when s.trim().isEmpty => null,
    String s => s.trim(),
    double d when d == d.roundToDouble() => d.toInt().toString(),
    _ => v.toString(),
  };

  final known = {for (final f in config) f.key};
  return [
    for (final f in config)
      if (text(data[f.key]) case final v?) (label: f.label, value: v),
    for (final MapEntry(:key, :value) in data.entries)
      if (!known.contains(key))
        if (text(value) case final v?) (label: key, value: v),
  ];
}
