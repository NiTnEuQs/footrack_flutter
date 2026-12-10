import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/components/player_photo.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/extensions/season_extension.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/domain/playing_time.dart";
import "package:footrack_front/pages/stats/domain/season_stats.dart";

class PlayerProfileScreen extends ConsumerWidget {
  const PlayerProfileScreen({super.key, required this.player});

  final Player player;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = _totals(ref);
    final futsal = ref.watch(seasonChoseProvider).getPitchFormat() ==
        PitchFormat.futsal;
    final name = player.getName(defaultValue: "Joueur");
    return Scaffold(
      appBar: AppBar(
        title: Text(name, style: Theme.of(context).textTheme.titleLarge),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.m),
        children: [
          Center(
            child: PlayerPhoto(
              photoUrl: player.getPhotoUrl(),
              size: 96,
            ),
          ),
          const SizedBox(height: Spacing.s),
          Text(
            name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: Spacing.m),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Spacing.s,
            runSpacing: Spacing.s,
            children: [
              _Stat(label: "Buts", value: "${totals.goals}"),
              _Stat(label: "Passes", value: "${totals.assists}"),
              _Stat(label: "Fautes", value: "${totals.fouls}"),
              if (futsal) _Stat(label: "Bleus", value: "${totals.blueCards}"),
              _Stat(label: "Jaunes", value: "${totals.yellowCards}"),
              _Stat(label: "Rouges", value: "${totals.redCards}"),
              _Stat(label: "Temps de jeu", value: "${totals.playingMinutes}'"),
            ],
          ),
        ],
      ),
    );
  }

  PlayerTotals _totals(WidgetRef ref) {
    final path = player.reference.path;
    final season = ref.watch(seasonChoseProvider);
    var totals = const PlayerTotals();
    if (season == null || path.isEmpty) return totals;
    for (final match in season.getMatchs(ref)) {
      if (match.getStatus() == MatchStatusEnum.none) continue;
      var goals = 0;
      var assists = 0;
      for (final goal in match.getGoals(ref)) {
        if (goal.scorer?.path == path) goals += 1;
        if (!goal.passerPending && goal.passer?.path == path) assists += 1;
      }
      final fouls =
          match.getFouls(ref).where((foul) => foul.player?.path == path).length;
      final counted = countCards([
        for (final card in match.getCards(ref))
          if (card.player?.path == path)
            if (cardColorFromStorage(card.color) case final color?) color,
      ]);
      final played = _minutes(ref, match, path);
      totals += PlayerTotals(
        goals: goals,
        assists: assists,
        fouls: fouls,
        blueCards: counted.blue,
        yellowCards: counted.yellow,
        redCards: counted.red,
        playingMinutes: played,
      );
    }
    return totals;
  }

  int _minutes(WidgetRef ref, Match match, String path) {
    final endSlots = <String, int>{};
    for (final squadPlayer in match.getSquad(ref)) {
      final id = squadPlayer.player?.path;
      final slot = squadPlayer.slot;
      if (id == null || slot == null) continue;
      endSlots[id] = slot;
    }
    final subs = <SubstitutionFact>[
      for (final sub in match.getSubstitutes(ref))
        if (sub.playerIn?.path != null &&
            sub.playerOut?.path != null &&
            sub.getTime() != null)
          SubstitutionFact(
            playerInId: sub.playerIn!.path,
            playerOutId: sub.playerOut!.path,
            minute: sub.getTime()!,
          ),
    ];
    final absences = <AbsenceFact>[
      for (final card in match.getCards(ref))
        if (card.player?.path != null && card.getTime() != null)
          AbsenceFact(
            playerId: card.player!.path,
            minute: card.getTime()!,
            sentOff: card.sentOff,
            sinBin: card.sinBin,
          ),
    ];
    final presence = presenceFromFacts(
      endSlots: endSlots,
      substitutions: subs,
      absences: absences,
    );
    final seconds = match.getTime() ?? 0;
    return playingMinutes(
          matchMinutes: seconds < 0 ? 0 : seconds ~/ 60,
          starters: presence.starters,
          events: presence.events,
        )[path] ??
        0;
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      child: Column(
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}
