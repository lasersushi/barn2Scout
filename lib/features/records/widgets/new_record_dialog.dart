import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/match_ref.dart';
import '../../../data/repositories/schedule_repository.dart';
import '../../../features/settings/cubit/settings_cubit.dart';

class NewRecordRequest {
  const NewRecordRequest({
    required this.teamNumber,
    required this.match,
    this.station,
    required this.eventKey,
    required this.scouterName,
    required this.isMatch,
  });

  final int teamNumber;

  /// The match being scouted. Unused for pit records.
  final MatchRef match;

  /// The slot the scout is watching, if they picked one.
  final DriverStation? station;
  final String eventKey;
  final String scouterName;
  final bool isMatch;
}

class NewRecordDialog extends StatefulWidget {
  /// [isPit] pre-selects pit mode and hides the match number field.
  const NewRecordDialog({super.key, this.isPit = false});

  final bool isPit;

  @override
  State<NewRecordDialog> createState() => _NewRecordDialogState();
}

class _NewRecordDialogState extends State<NewRecordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _team = TextEditingController();
  final _match = TextEditingController();
  late final TextEditingController _scouter;
  late final String _eventKey;
  late bool _isMatch;

  // The dropdowns keep their own displayed value; these only remember the
  // pick for submit, so no rebuild (and no setState) is needed.
  MatchLevel _level = MatchLevel.qual;
  DriverStation? _station;

  @override
  void initState() {
    super.initState();
    _isMatch = !widget.isPit;
    final settings = context.read<SettingsCubit>().state;
    _scouter = TextEditingController(text: settings.scouterName);
    _eventKey = settings.eventKeyOverride ??
        context.read<ScheduleRepository>().resolvedEventKey;
  }

  @override
  void dispose() {
    _team.dispose();
    _match.dispose();
    _scouter.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      NewRecordRequest(
        teamNumber: int.parse(_team.text.trim()),
        match: _isMatch
            ? MatchRef.of(_level, int.parse(_match.text.trim()))
            : MatchRef.of(MatchLevel.qual, 0),
        station: _isMatch ? _station : null,
        eventKey: _eventKey,
        scouterName: _scouter.text.trim(),
        isMatch: _isMatch,
      ),
    );
  }

  String? _requirePositiveInt(String? value) {
    final error = _requireInt(value);
    if (error != null) return error;
    return int.parse(value!.trim()) < 1 ? 'Must be 1 or more' : null;
  }

  String? _requireInt(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    if (int.tryParse(value.trim()) == null) return 'Numbers only';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isMatch ? 'Match scouting' : 'Pit scouting'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _team,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Team number'),
              validator: _requireInt,
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            ),
            if (_isMatch) ...[
              DropdownButtonFormField<MatchLevel>(
                initialValue: _level,
                decoration: const InputDecoration(labelText: 'Match type'),
                items: [
                  for (final level in MatchLevel.values)
                    DropdownMenuItem(value: level, child: Text(level.label)),
                ],
                onChanged: (level) => _level = level ?? MatchLevel.qual,
              ),
              TextFormField(
                controller: _match,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Match number',
                  helperText: 'Playoff 8 on the field display is 8',
                ),
                validator: _requirePositiveInt,
                onTapOutside: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
              ),
              DropdownButtonFormField<DriverStation?>(
                initialValue: null,
                decoration:
                    const InputDecoration(labelText: 'Driver station'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Not set')),
                  for (final station in DriverStation.values)
                    DropdownMenuItem(
                        value: station, child: Text(station.label)),
                ],
                onChanged: (station) => _station = station,
              ),
            ],
            TextFormField(
              controller: _scouter,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Scouter name'),
              onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              validator: (value) =>
                  (value == null || value.trim().isEmpty) ? 'Required' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Start')),
      ],
    );
  }
}
