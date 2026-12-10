import "dart:math";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/components/alert_goal.dart";
import "package:footrack_front/components/alert_substitute.dart";
import "package:footrack_front/components/ft_grid_tile.dart";
import "package:footrack_front/components/match_elapsed_clock.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/extensions/date_extensions.dart";
import "package:footrack_front/extensions/object_extensions.dart";
import "package:footrack_front/models/extensions/club_extension.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/opponent_extension.dart";
import "package:footrack_front/models/goal.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/models/player_event.dart";
import "package:footrack_front/models/substitute.dart";
import "package:footrack_front/pages/match/ui/live_lineup_tab.dart";
import "package:footrack_front/pages/squad/ui/squad_screen.dart";
import "package:footrack_front/utils/match_clock.dart";
import "package:wakelock_plus/wakelock_plus.dart";

class MatchScreen extends ConsumerStatefulWidget {
  const MatchScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _MatchScreenState();
}

class _MatchScreenState extends ConsumerState<MatchScreen>
    with SingleTickerProviderStateMixin {
  final MatchClockController _clock = MatchClockController();
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _addGoal() {
    showDialog(
      context: context,
      builder: (context) => const AlertGoal(),
    );
  }

  void _addSubstitute() {
    showDialog(
      context: context,
      builder: (_) => const AlertSubstitute(),
    );
  }

  void _openSquad() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SquadScreen(),
      ),
    );
  }

  void _updateOpponentGoal(int? opponentGoal) {
    ref.watch(dbProvider).updateOpponentGoal(
          ref.read(clubChoseProvider)?.id,
          ref.read(seasonChoseProvider)?.id,
          ref.read(matchChoseProvider)?.id,
          opponentGoal,
        );
  }

  void _startOrPauseMatch(Match match) {
    _commitMatchClock(match, statusAfterStartOrPause(match.getStatus()));
  }

  void _halfTimeOrStopMatch(Match match) {
    _commitMatchClock(match, statusAfterHalfTimeOrStop(match.getStatus()));
  }

  void _commitMatchClock(Match match, MatchStatusEnum? next) {
    if (next == null) return;

    final current = match.getStatus();
    final stored = current == MatchStatusEnum.none &&
            next == MatchStatusEnum.playingSecond
        ? secondHalfElapsed(match.getHalfTime())
        : Duration(seconds: match.getTime() ?? 0);
    _clock.sync(next, stored);

    final seconds = _clock.current.inSeconds;
    final anchor = _clock.segmentStartedAt;
    match
      ..status = next.name
      ..time = seconds
      ..clockAnchor = anchor;
    ref.read(dbProvider).updateMatchClock(
          ref.read(clubChoseProvider)?.id,
          ref.read(seasonChoseProvider)?.id,
          match.id,
          next.name,
          seconds,
          anchor,
        );
    setState(() {});
  }

  void _editEvent(PlayerEvent? event) {
    if (event is Goal) {
      _editGoal(event);
    } else if (event is Substitute) {
      _editSubstitute(event);
    }
  }

  void _editGoal(Goal? goal) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertGoal(
          goal: goal,
        );
      },
    );
  }

  void _editSubstitute(Substitute? substitute) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertSubstitute(
          substitute: substitute,
        );
      },
    );
  }

  Future<bool> _onWillPop(bool pop, dynamic _) async {
    WakelockPlus.disable();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    var club = ref.watch(clubChoseProvider);
    var season = ref.watch(seasonChoseProvider);
    var matchChose = ref.watch(matchChoseProvider);
    Match? match = season?.let(
      (it) => ref
          .watch(it.matchsProvider)
          .where((e) => e.id == matchChose?.id)
          .firstOrNull,
    );
    var goals = match.getGoals(ref);
    var substitutes = match.getSubstitutes(ref);
    var opponent = match.getOpponent(ref);

    return PopScope(
      onPopInvokedWithResult: _onWillPop,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            opponent.getName(),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        body: match == null
            ? Center(
                child: Text(
                  "Match non disponible",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Spacing.xs2),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: Spacing.xs2,
                            horizontal: Spacing.xs,
                          ),
                          child: Center(
                            child: Text(
                              match.getDate().formatWithTimeAndDay(),
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: Spacing.xs2,
                            horizontal: Spacing.xs,
                          ),
                          child: Center(
                            child: _matchTimeLabel(match),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: Spacing.xs2,
                            horizontal: Spacing.xs,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.max,
                            children: [
                              Flexible(
                                flex: 3,
                                fit: FlexFit.tight,
                                child: Center(
                                  child: Text(
                                    club.getTeamName(
                                      defaultValue: "Votre équipe",
                                    ),
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                              Flexible(
                                flex: 2,
                                child: Center(
                                  child: Text(
                                    "${match.getTotalScoreTeam(ref)} - ${match.getScoreOpponent()}",
                                    maxLines: 2,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ),
                              ),
                              Flexible(
                                flex: 3,
                                fit: FlexFit.tight,
                                child: Center(
                                  child: Text(
                                    opponent.getName(
                                      defaultValue: "Adversaire",
                                    ),
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  TabBar(
                    controller: _tabs,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    tabs: const [
                      Tab(text: "Match"),
                      Tab(text: "Composition / live"),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabs,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        Column(
                          children: [
                            Expanded(
                              child: EventsListPage(
                                events: <PlayerEvent>[...goals, ...substitutes]
                                  ..sort(
                                    (a, b) => b.createdAt.compare(
                                      a.createdAt,
                                      nullIsFirst: true,
                                    ),
                                  )
                                  ..sort(
                                    (a, b) => b.getTime().compare(
                                      a.getTime(),
                                      nullIsFirst: true,
                                    ),
                                  ),
                                onEventLongPress: _editEvent,
                              ),
                            ),
                            MatchDashboard(
                              match: match,
                              onGoalClicked: _addGoal,
                              onSubstituteClicked: _addSubstitute,
                              onSquadClicked: _openSquad,
                              onOpponentGoalClicked: () {
                                _updateOpponentGoal(
                                  match.getScoreOpponent() + 1,
                                );
                              },
                              onOpponentGoalLongPress: () {
                                _updateOpponentGoal(
                                  max(0, match.getScoreOpponent() - 1),
                                );
                              },
                              onStartClicked: () => _startOrPauseMatch(match),
                              onStopClicked: () => _halfTimeOrStopMatch(match),
                            ),
                          ],
                        ),
                        LiveLineupTab(match: match),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _matchTimeLabel(Match match) {
    final status = match.getStatus();
    if (status != MatchStatusEnum.none) {
      return MatchElapsedClock(
        controller: _clock,
        status: status,
        baseSeconds: match.getTime() ?? 0,
        segmentStartedAt: status.runsClock ? match.clockAnchor : null,
      );
    }

    if (match.getDate().hasPassed()) {
      return Text(
        match.getResultString(ref),
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: match.getResultColor(ref),
              fontWeight: FontWeight.bold,
            ),
      );
    }

    return Text(
      match.getTime() != null ? "${match.getTime()}'" : "N'a pas encore débuté",
      style: Theme.of(context).textTheme.bodyLarge,
    );
  }
}

class EventsListPage extends ConsumerWidget {
  const EventsListPage({
    super.key,
    required this.events,
    this.onEventTap,
    this.onEventLongPress,
  });

  final List<PlayerEvent> events;
  final Function(PlayerEvent? event)? onEventTap;
  final Function(PlayerEvent? event)? onEventLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return events.isEmpty
        ? Center(
            child: Text(
              "Aucun évènement",
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          )
        : ListView.separated(
            itemCount: events.length,
            separatorBuilder: (context, index) {
              return Container(
                height: 1,
                color: Colors.black.withAlpha(10),
              );
            },
            itemBuilder: (context, index) {
              var event = events[index];

              return InkWell(
                onTap: () {
                  onEventTap?.let((it) {
                    it(event);
                  });
                },
                onLongPress: () {
                  onEventLongPress?.let((it) {
                    it(event);
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.xs,
                    vertical: Spacing.s,
                  ),
                  child: Row(
                    children: [
                      event.getIcon() ?? Container(),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Spacing.xs,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              event.getTitle(ref),
                              event.getSubtitle(ref),
                            ],
                          ),
                        ),
                      ),
                      if (event.getTime() != null)
                        Text(
                          "${event.getTime()}'",
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                    ],
                  ),
                ),
              );
            },
          );
  }
}

String _startOrPauseTitle(MatchStatusEnum status) {
  switch (status) {
    case MatchStatusEnum.none:
      return "Début";
    case MatchStatusEnum.playingFirst:
    case MatchStatusEnum.playingSecond:
      return "Temps mort";
    case MatchStatusEnum.pausedFirst:
    case MatchStatusEnum.pausedSecond:
      return "Reprise";
    case MatchStatusEnum.finished:
      return "Temps mort";
  }
}

class MatchDashboard extends StatelessWidget {
  const MatchDashboard({
    super.key,
    required this.match,
    this.onGoalClicked,
    this.onSubstituteClicked,
    this.onSquadClicked,
    this.onStartClicked,
    this.onStopClicked,
    this.onOpponentGoalClicked,
    this.onOpponentGoalLongPress,
  });

  final Match match;
  final Function()? onGoalClicked;
  final Function()? onSubstituteClicked;
  final Function()? onSquadClicked;
  final Function()? onStartClicked;
  final Function()? onStopClicked;
  final Function()? onOpponentGoalClicked;
  final Function()? onOpponentGoalLongPress;

  @override
  Widget build(BuildContext context) {
    final status = match.getStatus();
    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 4,
      children: [
        FTGridTile(
          icon: Icons.sports_soccer,
          title: "But",
          onTap: onGoalClicked,
          color: Colors.green,
        ),
        FTGridTile(
          icon: Icons.person_add,
          title: "Changements",
          onTap: onSubstituteClicked,
          color: Colors.green,
        ),
        FTGridTile(
          icon: Icons.groups,
          title: "Tactique",
          onTap: onSquadClicked,
          color: Colors.blue,
        ),
        FTGridTile(
          icon: Icons.sports_soccer,
          title: "But adverse",
          onTap: onOpponentGoalClicked,
          color: Colors.red,
          onLongPress: onOpponentGoalLongPress,
        ),
        FTGridTile(
          icon: status.runsClock ? Icons.pause : Icons.play_arrow,
          title: _startOrPauseTitle(status),
          onTap: onStartClicked,
          enabled: statusAfterStartOrPause(status) != null,
        ),
        FTGridTile(
          icon: status == MatchStatusEnum.none
              ? Icons.looks_two_rounded
              : Icons.stop,
          title: status == MatchStatusEnum.none ? "Mi-temps" : "Fin du match",
          onTap: onStopClicked,
          enabled: statusAfterHalfTimeOrStop(status) != null,
        ),
      ],
    );
  }
}
