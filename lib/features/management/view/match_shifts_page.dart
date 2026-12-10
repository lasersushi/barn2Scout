import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/match_ref.dart';
import '../../../data/models/scout_profile.dart';
import '../../../data/models/scout_shift.dart';
import '../../../data/repositories/assignment_repository.dart';
import '../cubit/match_shifts_cubit.dart';

/// Admin screen for handing out match scouting shifts: which scout watches
/// which driver station for which quals. Each scout then sees their matches,
/// with teams filled in from the schedule, above their match records.
class MatchShiftsPage extends StatelessWidget {
  const MatchShiftsPage({
    super.key,
    required this.eventKey,
    required this.profiles,
  });

  final String eventKey;
  final List<ScoutProfile> profiles;

  static Future<void> push(
    BuildContext context, {
    required String eventKey,
    required List<ScoutProfile> profiles,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (ctx) => MatchShiftsCubit(
            ctx.read<AssignmentRepository>(),
            eventKey: eventKey,
          ),
          child: MatchShiftsPage(eventKey: eventKey, profiles: profiles),
        ),
      ),
    );
  }

  String _nameOf(String userId) {
    for (final p in profiles) {
      if (p.userId == userId) return p.displayName;
    }
    return 'Unknown scout';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Match shifts')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: profiles.isEmpty
            ? null
            : () => _AddShiftSheet.show(context, profiles),
        icon: const Icon(Icons.add),
        label: const Text('Add shift'),
      ),
      body: BlocBuilder<MatchShiftsCubit, List<ScoutShift>>(
        builder: (context, shifts) {
          if (shifts.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No shifts yet.\nGive a scout a driver station and a run of '
                  'quals, and their matches show up on their phone with the '
                  'teams filled in.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              for (final station in DriverStation.values) ...[
                _StationHeader(station),
                ...shifts
                    .where((s) => s.station == station.key)
                    .map(
                      (s) => ListTile(
                        dense: true,
                        title: Text(s.rangeLabel),
                        subtitle: Text(_nameOf(s.userId)),
                        trailing: IconButton(
                          tooltip: 'Remove shift',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmRemove(context, s),
                        ),
                      ),
                    ),
                if (!shifts.any((s) => s.station == station.key))
                  const ListTile(dense: true, title: Text('Nobody yet')),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmRemove(BuildContext context, ScoutShift shift) async {
    final cubit = context.read<MatchShiftsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final station = shift.driverStation?.label ?? shift.station;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove shift?'),
        content: Text(
          '${_nameOf(shift.userId)} on $station for ${shift.rangeLabel}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final error = await cubit.remove(shift);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    }
  }
}

class _StationHeader extends StatelessWidget {
  const _StationHeader(this.station);

  final DriverStation station;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        station.label.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: station.isRed ? Colors.red.shade700 : Colors.blue.shade700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _AddShiftSheet extends StatefulWidget {
  const _AddShiftSheet({required this.profiles});

  final List<ScoutProfile> profiles;

  static Future<void> show(BuildContext context, List<ScoutProfile> profiles) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BlocProvider.value(
        value: context.read<MatchShiftsCubit>(),
        child: _AddShiftSheet(profiles: profiles),
      ),
    );
  }

  @override
  State<_AddShiftSheet> createState() => _AddShiftSheetState();
}

class _AddShiftSheetState extends State<_AddShiftSheet> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();

  // The dropdowns keep their own displayed value; these only remember the
  // pick for submit, so no setState is needed.
  String? _userId;
  DriverStation? _station;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  String? _requireInt(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    if (int.tryParse(value.trim()) == null) return 'Numbers only';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<MatchShiftsCubit>().add(
      userId: _userId!,
      station: _station!,
      first: int.parse(_first.text.trim()),
      last: int.parse(_last.text.trim()),
    );
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add shift', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(labelText: 'Scout'),
              items: [
                for (final p in widget.profiles)
                  DropdownMenuItem(value: p.userId, child: Text(p.displayName)),
              ],
              onChanged: (id) => _userId = id,
              validator: (id) => id == null ? 'Pick a scout' : null,
            ),
            DropdownButtonFormField<DriverStation>(
              decoration: const InputDecoration(labelText: 'Driver station'),
              items: [
                for (final s in DriverStation.values)
                  DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (s) => _station = s,
              validator: (s) => s == null ? 'Pick a station' : null,
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _first,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'First qual'),
                    validator: _requireInt,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _last,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Last qual'),
                    validator: _requireInt,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    );
  }
}
