import "package:flutter/material.dart";
import "package:flutter_layout_grid/flutter_layout_grid.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/app/modifiers.dart";
import "package:footrack_front/components/ft_stat_tile.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/extensions/date_extensions.dart";
import "package:footrack_front/models/extensions/match_card_extension.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/match_foul_extension.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/extensions/season_extension.dart";
import "package:footrack_front/models/extensions/squad_player_extension.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/domain/playing_time.dart";
import "package:footrack_front/pages/stats/domain/season_stats.dart";
import "package:footrack_front/pages/stats/ui/stat_detail_screen.dart";

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  @override
  Widget build(BuildContext context) {
    final season = ref.watch(seasonChoseProvider);
    if (season == null) {
      return Text(
        "Stats non disponibles",
        style: Theme.of(context).textTheme.bodyMedium,
      ).centered();
    }
    final played = season.playedMatchs(ref);
    final hasStats = played.isNotEmpty;
    final figures = _figures(played);
    final surface = Theme.of(context).colorScheme.surfaceContainer;
    final bestScorer = season.bestScorer(ref);
    final bestPasser = season.bestPasser(ref);
    final foulLeader = figures.foulRanking.firstOrNull;
    final timeLeader = figures.playingRanking.firstOrNull;
    final futsal = season.getPitchFormat() == PitchFormat.futsal;
    final yellowLeader = figures.yellowRanking.firstOrNull;
    final redLeader = figures.redRanking.firstOrNull;
    final blueLeader = figures.blueRanking.firstOrNull;

    final tiles = <Widget>[
      if (bestScorer?.key != null && bestScorer?.value != null)
        _individual(
          icon: const Icon(Icons.sports_soccer, color: Colors.amber, size: 40),
          value: bestScorer!.key.getName(defaultValue: "-"),
          title: "meilleur buteur",
          subtitle: "avec ${bestScorer.value} buts",
          background: surface,
          onTap: () => _open(
            title: "Buts",
            unit: "buts",
            plots: figures.goalsFor,
            ranking: _ranking(season.scorers(ref)),
          ),
        ),
      if (bestPasser?.key != null && bestPasser?.value != null)
        _individual(
          icon: const Icon(Icons.auto_awesome,
              color: Colors.purpleAccent, size: 40),
          value: bestPasser!.key.getName(),
          title: "meilleur passeur",
          subtitle: "avec ${bestPasser.value} passes",
          background: surface,
          onTap: () => _open(
            title: "Passes",
            unit: "passes",
            plots: figures.assists,
            ranking: _ranking(season.passers(ref)),
          ),
        ),
      if (foulLeader != null)
        _individual(
          icon: const Icon(Icons.sports, color: Colors.deepOrange, size: 40),
          value: foulLeader.name,
          title: "plus de fautes",
          subtitle: "avec ${foulLeader.total} fautes",
          background: surface,
          onTap: () => _open(
            title: "Fautes",
            unit: "fautes",
            plots: figures.fouls,
            ranking: figures.foulRanking,
          ),
        ),
      if (timeLeader != null)
        _individual(
          icon: const Icon(Icons.timer, color: Colors.teal, size: 40),
          value: timeLeader.name,
          title: "plus de temps de jeu",
          subtitle: "avec ${timeLeader.total}'",
          background: surface,
          onTap: () => _open(
            title: "Temps de jeu",
            unit: "min",
            plots: figures.playing,
            ranking: figures.playingRanking,
          ),
        ),
      if (futsal && blueLeader != null)
        _individual(
          icon: const Icon(Icons.style, color: Color(0xFF1565C0), size: 40),
          value: blueLeader.name,
          title: "plus de bleus",
          subtitle: "avec ${blueLeader.total} bleus",
          background: surface,
          onTap: () => _open(
            title: "Cartons bleus",
            unit: "bleus",
            plots: figures.blueCards,
            ranking: figures.blueRanking,
          ),
        ),
      if (yellowLeader != null)
        _individual(
          icon: const Icon(Icons.style, color: Color(0xFFF9A825), size: 40),
          value: yellowLeader.name,
          title: "plus de jaunes",
          subtitle: "avec ${yellowLeader.total} jaunes",
          background: surface,
          onTap: () => _open(
            title: "Cartons jaunes",
            unit: "jaunes",
            plots: figures.yellowCards,
            ranking: figures.yellowRanking,
          ),
        ),
      if (redLeader != null)
        _individual(
          icon: const Icon(Icons.style, color: Color(0xFFC62828), size: 40),
          value: redLeader.name,
          title: "plus de rouges",
          subtitle: "avec ${redLeader.total} rouges",
          background: surface,
          onTap: () => _open(
            title: "Cartons rouges",
            unit: "rouges",
            plots: figures.redCards,
            ranking: figures.redRanking,
          ),
        ),
    ];

    return Column(
      spacing: Spacing.xs3,
      children: [
        Text(
          !hasStats
              ? "Stats"
              : "Stats arrêtées au ${played.firstOrNull.getDate().format()}",
          style: Theme.of(context).textTheme.bodyMedium,
        ).padding(const EdgeInsets.symmetric(vertical: Spacing.xs)),
        LayoutGrid(
          columnSizes: [1.fr, 1.fr],
          rowSizes: const [auto, auto, auto],
          columnGap: Spacing.xs3,
          rowGap: Spacing.xs3,
          children: [
            _team(
              icon:
                  const Icon(Icons.emoji_events, color: Colors.amber, size: 40),
              value: "${season.winsPercent(ref).toStringAsFixed(0)}%",
              title: "de victoires",
              subtitle:
                  "${season.nbWins(ref)} victoires sur ${season.nbPlayedMatchs(ref)} matchs",
              background: surface,
              radius:
                  const BorderRadius.only(topLeft: Radius.circular(Spacing.m)),
              onTap: () =>
                  _open(title: "Victoires", unit: "", plots: figures.wins),
            ),
            _team(
              icon: const Icon(Icons.plus_one_outlined,
                  color: Colors.blue, size: 40),
              value: "${season.pointsPercent(ref).toStringAsFixed(0)}%",
              title: "de points pris",
              subtitle:
                  "${season.nbPoints(ref)} points sur ${season.nbMaxPoints(ref)} possibles",
              background: surface,
              radius:
                  const BorderRadius.only(topRight: Radius.circular(Spacing.m)),
              onTap: () =>
                  _open(title: "Points", unit: "pts", plots: figures.points),
            ),
            _team(
              icon: const Icon(Icons.sports_soccer,
                  color: Colors.lightGreen, size: 40),
              value: season.goalsForRatio(ref).toStringAsFixed(2),
              title: "buts mis/match",
              subtitle:
                  "${season.nbGoalsFor(ref)} buts en ${season.nbPlayedMatchs(ref)} matchs",
              background: surface,
              onTap: () => _open(
                  title: "Buts mis", unit: "buts", plots: figures.goalsFor),
            ),
            _team(
              icon:
                  const Icon(Icons.sports_soccer, color: Colors.red, size: 40),
              value: season.goalsAgainstRatio(ref).toStringAsFixed(2),
              title: "buts pris/match",
              subtitle:
                  "${season.nbGoalsAgainst(ref)} buts en ${season.nbPlayedMatchs(ref)} matchs",
              background: surface,
              onTap: () => _open(
                title: "Buts pris",
                unit: "buts",
                plots: figures.goalsAgainst,
              ),
            ),
            _team(
              icon:
                  const Icon(Icons.sports, color: Colors.deepOrange, size: 40),
              value: chartTickLabel(
                perMatch(figures.foulTotal, played.length),
              ),
              title: "fautes/match",
              subtitle:
                  "${figures.foulTotal} fautes en ${played.length} matchs",
              background: surface,
              onTap: () =>
                  _open(title: "Fautes", unit: "fautes", plots: figures.fouls),
            ),
            _team(
              icon: const Icon(Icons.timer, color: Colors.teal, size: 40),
              value:
                  "${perMatch(figures.playingTotal, figures.appearances).toStringAsFixed(0)}'",
              title: "temps de jeu moyen",
              subtitle:
                  "${figures.playingTotal}' sur ${figures.appearances} présences",
              background: surface,
              onTap: () => _open(
                title: "Temps de jeu",
                unit: "min",
                plots: figures.playing,
              ),
            ),
          ],
        ),
        for (var index = 0; index < tiles.length; index++)
          index == tiles.length - 1
              ? tiles[index].clipRRect(
                  const BorderRadius.only(
                    bottomLeft: Radius.circular(Spacing.m),
                    bottomRight: Radius.circular(Spacing.m),
                  ),
                )
              : tiles[index],
      ],
    ).scrollableVertical().padding(
          const EdgeInsets.only(
            left: Spacing.m,
            right: Spacing.m,
            top: Spacing.m,
          ),
        );
  }

  void _open({
    required String title,
    required String unit,
    required List<MatchPlot> plots,
    List<RankedTotal> ranking = const [],
  }) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatDetailScreen(
          title: title,
          unit: unit,
          plots: plots,
          ranking: ranking,
        ),
      ),
    );
  }

  List<RankedTotal> _ranking(Iterable<MapEntry<Player?, int>>? entries) {
    if (entries == null) return const [];
    return [
      for (final entry in entries)
        if (entry.key != null)
          RankedTotal(
            id: entry.key!.id,
            name: entry.key.getName(defaultValue: "Joueur"),
            total: entry.value,
          ),
    ];
  }

  Widget _team({
    required Icon icon,
    required String value,
    required String title,
    required String subtitle,
    required Color background,
    required VoidCallback onTap,
    BorderRadius? radius,
  }) {
    final tile = FTStatTile(
      icon: icon,
      value: value,
      title: title,
      subtitle: subtitle,
      backgroundColor: background,
      onTap: onTap,
    ).fillMaxWidth();
    if (radius == null) return tile;
    return tile.clipRRect(radius);
  }

  Widget _individual({
    required Icon icon,
    required String value,
    required String title,
    required String subtitle,
    required Color background,
    required VoidCallback onTap,
  }) {
    return FTStatTile(
      icon: icon,
      value: value,
      title: title,
      subtitle: subtitle,
      backgroundColor: background,
      onTap: onTap,
    ).fillMaxWidth();
  }

  _SeasonFigures _figures(List<Match> played) {
    final ordered = [...played]..sort((a, b) {
        final left = a.getDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
        final right = b.getDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
        return left.compareTo(right);
      });
    final wins = <MatchPlot>[];
    final points = <MatchPlot>[];
    final goalsFor = <MatchPlot>[];
    final goalsAgainst = <MatchPlot>[];
    final fouls = <MatchPlot>[];
    final assists = <MatchPlot>[];
    final playing = <MatchPlot>[];
    final blueCards = <MatchPlot>[];
    final yellowCards = <MatchPlot>[];
    final redCards = <MatchPlot>[];
    final foulTotals = <String, int>{};
    final minuteTotals = <String, int>{};
    final blueTotals = <String, int>{};
    final yellowTotals = <String, int>{};
    final redTotals = <String, int>{};
    final names = <String, String>{};
    var foulTotal = 0;
    var playingTotal = 0;
    var appearances = 0;

    for (final match in ordered) {
      final date = match.getDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      final label = _label(date);
      final matchFouls = match.getFouls(ref);
      final matchGoals = match.getGoals(ref);
      final scored = matchGoals.length;
      final conceded = match.getScoreOpponent();
      final won = match.isWon(ref);
      final even = match.isEven(ref);
      wins.add(MatchPlot(date: date, label: label, value: won ? 1 : 0));
      points.add(
          MatchPlot(date: date, label: label, value: won ? 3 : (even ? 1 : 0)));
      goalsFor
          .add(MatchPlot(date: date, label: label, value: scored.toDouble()));
      goalsAgainst
          .add(MatchPlot(date: date, label: label, value: conceded.toDouble()));
      fouls.add(MatchPlot(
          date: date, label: label, value: matchFouls.length.toDouble()));
      foulTotal += matchFouls.length;
      var assistCount = 0;
      for (final goal in matchGoals) {
        if (!goal.passerPending && goal.passer != null) assistCount += 1;
      }
      assists.add(
          MatchPlot(date: date, label: label, value: assistCount.toDouble()));
      var blue = 0;
      var yellow = 0;
      var red = 0;
      for (final card in match.getCards(ref)) {
        final id = card.player?.path;
        if (id != null && id.isNotEmpty) {
          names[id] = card.getPlayer(ref).getName(defaultValue: "Joueur");
        }
        final color = cardColorFromStorage(card.color);
        switch (color) {
          case CardColor.blue:
            blue += 1;
            if (id != null && id.isNotEmpty) {
              blueTotals[id] = (blueTotals[id] ?? 0) + 1;
            }
          case CardColor.yellow:
            yellow += 1;
            if (id != null && id.isNotEmpty) {
              yellowTotals[id] = (yellowTotals[id] ?? 0) + 1;
            }
          case CardColor.red:
            red += 1;
            if (id != null && id.isNotEmpty) {
              redTotals[id] = (redTotals[id] ?? 0) + 1;
            }
          case null:
            break;
        }
      }
      blueCards
          .add(MatchPlot(date: date, label: label, value: blue.toDouble()));
      yellowCards
          .add(MatchPlot(date: date, label: label, value: yellow.toDouble()));
      redCards.add(MatchPlot(date: date, label: label, value: red.toDouble()));
      for (final foul in matchFouls) {
        final id = foul.player?.path;
        if (id == null || id.isEmpty) continue;
        foulTotals[id] = (foulTotals[id] ?? 0) + 1;
        names[id] = foul.getPlayer(ref).getName(defaultValue: "Joueur");
      }
      if (match.getStatus() == MatchStatusEnum.none) {
        playing.add(MatchPlot(date: date, label: label, value: 0));
        continue;
      }
      final minutes = _matchMinutes(match, names, minuteTotals);
      playingTotal += minutes.total;
      appearances += minutes.appearances;
      playing.add(
          MatchPlot(date: date, label: label, value: minutes.total.toDouble()));
    }

    return _SeasonFigures(
      wins: wins,
      points: points,
      goalsFor: goalsFor,
      goalsAgainst: goalsAgainst,
      fouls: fouls,
      assists: assists,
      playing: playing,
      blueCards: blueCards,
      yellowCards: yellowCards,
      redCards: redCards,
      foulTotal: foulTotal,
      playingTotal: playingTotal,
      appearances: appearances,
      foulRanking: rankTotals(foulTotals, names),
      playingRanking: rankTotals(minuteTotals, names),
      blueRanking: rankTotals(blueTotals, names),
      yellowRanking: rankTotals(yellowTotals, names),
      redRanking: rankTotals(redTotals, names),
    );
  }

  _MinuteSum _matchMinutes(
    Match match,
    Map<String, String> names,
    Map<String, int> minuteTotals,
  ) {
    final endSlots = <String, int>{};
    for (final squadPlayer in match.getSquad(ref)) {
      final id = squadPlayer.player?.path;
      if (id == null || id.isEmpty) continue;
      names[id] = squadPlayer.getPlayer(ref).getName(defaultValue: "Joueur");
      final slot = squadPlayer.slot;
      if (slot != null) endSlots[id] = slot;
    }
    final presence = presenceFromFacts(
      endSlots: endSlots,
      substitutions: [
        for (final sub in match.getSubstitutes(ref))
          if (sub.playerIn?.path != null &&
              sub.playerOut?.path != null &&
              sub.getTime() != null)
            SubstitutionFact(
              playerInId: sub.playerIn!.path,
              playerOutId: sub.playerOut!.path,
              minute: sub.getTime()!,
            ),
      ],
      absences: [
        for (final card in match.getCards(ref))
          if (card.player?.path != null && card.getTime() != null)
            AbsenceFact(
              playerId: card.player!.path,
              minute: card.getTime()!,
              sentOff: card.sentOff,
              sinBin: card.sinBin,
            ),
      ],
    );
    final seconds = match.getTime() ?? 0;
    final played = playingMinutes(
      matchMinutes: seconds < 0 ? 0 : seconds ~/ 60,
      starters: presence.starters,
      events: presence.events,
    );
    var total = 0;
    var appearances = 0;
    played.forEach((id, minutes) {
      if (minutes <= 0) return;
      total += minutes;
      appearances += 1;
      minuteTotals[id] = (minuteTotals[id] ?? 0) + minutes;
    });
    return _MinuteSum(total, appearances);
  }

  String _label(DateTime date) {
    final day = date.day.toString().padLeft(2, "0");
    final month = date.month.toString().padLeft(2, "0");
    return "$day/$month";
  }
}

class _MinuteSum {
  const _MinuteSum(this.total, this.appearances);

  final int total;
  final int appearances;
}

class _SeasonFigures {
  const _SeasonFigures({
    required this.wins,
    required this.points,
    required this.goalsFor,
    required this.goalsAgainst,
    required this.fouls,
    required this.assists,
    required this.playing,
    required this.blueCards,
    required this.yellowCards,
    required this.redCards,
    required this.foulTotal,
    required this.playingTotal,
    required this.appearances,
    required this.foulRanking,
    required this.playingRanking,
    required this.blueRanking,
    required this.yellowRanking,
    required this.redRanking,
  });

  final List<MatchPlot> wins;
  final List<MatchPlot> points;
  final List<MatchPlot> goalsFor;
  final List<MatchPlot> goalsAgainst;
  final List<MatchPlot> fouls;
  final List<MatchPlot> assists;
  final List<MatchPlot> playing;
  final List<MatchPlot> blueCards;
  final List<MatchPlot> yellowCards;
  final List<MatchPlot> redCards;
  final int foulTotal;
  final int playingTotal;
  final int appearances;
  final List<RankedTotal> foulRanking;
  final List<RankedTotal> playingRanking;
  final List<RankedTotal> blueRanking;
  final List<RankedTotal> yellowRanking;
  final List<RankedTotal> redRanking;
}
