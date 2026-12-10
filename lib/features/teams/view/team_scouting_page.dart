import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../data/models/pit_scouting_record.dart';
import '../../../data/models/scouting_record.dart';
import '../../../data/repositories/pit_scouting_repository.dart';
import '../../../data/repositories/scouting_repository.dart';
import '../../scouting/config/answer_labels.dart';
import '../../scouting/config/game_config.dart';
import '../../scouting/config/pit_config.dart';
import '../cubit/team_scouting_cubit.dart';

/// Everything our scouts wrote about one team, grouped by event: pit answers
/// first, then each match. Read-only, and kept apart from the TBA dossier on
/// purpose: human scouting is for reading, never for rankings or predictions.
class TeamScoutingPage extends StatelessWidget {
  const TeamScoutingPage({super.key, required this.team});

  final int team;

  static Future<void> push(BuildContext context, {required int team}) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (ctx) => TeamScoutingCubit(
            ctx.read<ScoutingRepository>(),
            ctx.read<PitScoutingRepository>(),
            team: team,
          )..load(),
          child: TeamScoutingPage(team: team),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Team $team scouting')),
      body: BlocBuilder<TeamScoutingCubit, TeamScoutingState>(
        builder: (context, state) => switch (state) {
          TeamScoutingLoading() => const Center(
            child: CircularProgressIndicator(),
          ),
          TeamScoutingError(:final message) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(message, textAlign: TextAlign.center),
            ),
          ),
          TeamScoutingLoaded s when s.isEmpty => const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Nobody has scouted this team yet.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          TeamScoutingLoaded s => ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              for (final event in s.eventKeys) ...[
                _EventHeader(event),
                for (final pit in s.pitsAt(event)) _PitCard(record: pit),
                for (final match in s.matchesAt(event))
                  _MatchCard(record: match),
              ],
            ],
          ),
        },
      ),
    );
  }
}

class _EventHeader extends StatelessWidget {
  const _EventHeader(this.eventKey);

  final String eventKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        eventKey.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _PitCard extends StatelessWidget {
  const _PitCard({required this.record});

  final PitScoutingRecord record;

  @override
  Widget build(BuildContext context) {
    return _RecordCard(
      title: 'Pit',
      byline: _byline(record.scouterName, record.timestamp),
      answers: answersFrom(record.pitData, kPitScoutingConfig),
      notes: record.notes,
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.record});

  final ScoutingRecord record;

  @override
  Widget build(BuildContext context) {
    final station = record.driverStation;
    return _RecordCard(
      title: [
        record.match.label,
        if (station != null) station.label,
      ].join(' · '),
      byline: _byline(record.scouterName, record.timestamp),
      answers: [
        ...answersFrom(record.autoData, kDefaultGameConfig),
        ...answersFrom(record.teleopData, kDefaultGameConfig),
        ...answersFrom(record.endgameData, kDefaultGameConfig),
      ],
      notes: record.notes,
    );
  }
}

String _byline(String scouter, DateTime when) {
  final date = DateFormat('MMM d, h:mm a').format(when);
  return scouter.isEmpty ? date : '$scouter · $date';
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.title,
    required this.byline,
    required this.answers,
    required this.notes,
  });

  final String title;
  final String byline;
  final List<Answer> answers;
  final String notes;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final label = TextStyle(fontSize: 13, color: cs.onSurfaceVariant);
    const value = TextStyle(fontSize: 13, fontWeight: FontWeight.w600);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              Text(byline, style: label),
              const SizedBox(height: 8),
              for (final a in answers)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(a.label, style: label)),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          a.value,
                          style: value,
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ),
              if (notes.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(notes.trim(), style: const TextStyle(fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
