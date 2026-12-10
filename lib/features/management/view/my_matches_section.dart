import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/scout_job.dart';
import '../../scouting/view/scouting_form_page.dart';
import '../../settings/cubit/settings_cubit.dart';
import '../cubit/my_matches_cubit.dart';

/// How many of the scout's next matches to list. The rest are counted in the
/// header; a scout only needs the next few in the stands.
const _shown = 3;

/// "My matches" box above the match records list: the scout's next matches
/// from their shifts, each one tap away from a form with the team filled in.
class MyMatchesSection extends StatelessWidget {
  const MyMatchesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyMatchesCubit, MyMatchesState>(
      builder: (context, state) => switch (state) {
        MyMatchesEmpty() => const SizedBox.shrink(),
        MyMatchesLoaded s => _Matches(state: s),
      },
    );
  }
}

class _Matches extends StatelessWidget {
  const _Matches({required this.state});

  final MyMatchesLoaded state;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final next = state.remaining.take(_shown).toList();
    final shifts = state.shifts
        .map((s) => '${s.driverStation?.label ?? s.station} ${s.rangeLabel}')
        .join(', ');

    final String status;
    if (state.jobs.isEmpty) {
      status = 'Schedule not out yet';
    } else if (state.allDone) {
      status = 'All done';
    } else {
      status = '${state.remaining.length} to go';
    }

    return Container(
      color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
            child: Row(
              children: [
                Icon(
                  state.allDone ? Icons.check_circle : Icons.event_seat,
                  size: 18,
                  color: state.allDone ? Colors.green.shade700 : cs.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'MY MATCHES',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.primary,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                Text(
                  status,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: state.allDone
                        ? Colors.green.shade700
                        : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(42, 0, 16, 6),
            child: Text(
              shifts,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
          ...next.map((job) => _JobTile(job: job, eventKey: state.eventKey)),
          const SizedBox(height: 8),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.job, required this.eventKey});

  final ScoutJob job;
  final String eventKey;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final team = job.teamNumber;
    final stationColor =
        job.station.isRed ? Colors.red.shade700 : Colors.blue.shade700;

    return ListTile(
      dense: true,
      leading: Icon(Icons.circle, size: 14, color: stationColor),
      title: Text('${job.match.label}  ·  ${job.station.label}'),
      subtitle: Text(
        team == null ? 'Team not on the schedule yet' : 'Team $team',
        style: TextStyle(color: cs.onSurfaceVariant),
      ),
      trailing: team == null ? null : const Icon(Icons.chevron_right, size: 20),
      onTap: team == null ? null : () => _start(context, team),
    );
  }

  Future<void> _start(BuildContext context, int team) async {
    final scouterName = context.read<SettingsCubit>().state.scouterName;
    await Navigator.of(context).push(
      ScoutingFormPage.route(
        isMatch: true,
        teamNumber: team,
        match: job.match,
        station: job.station,
        eventKey: eventKey,
        scouterName: scouterName,
      ),
    );
  }
}
