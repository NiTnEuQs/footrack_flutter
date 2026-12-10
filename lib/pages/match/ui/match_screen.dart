import "dart:math";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/components/alert_goal.dart";
import "package:footrack_front/components/alert_substitute.dart";
import "package:footrack_front/components/match_elapsed_clock.dart";
import "package:footrack_front/components/player_photo.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/database/live_change.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/enums/player_roles_enum.dart";
import "package:footrack_front/extensions/date_extensions.dart";
import "package:footrack_front/extensions/object_extensions.dart";
import "package:footrack_front/models/extensions/club_extension.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/opponent_extension.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/extensions/squad_player_extension.dart";
import "package:footrack_front/models/goal.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/models/match_card.dart";
import "package:footrack_front/models/match_foul.dart";
import "package:footrack_front/models/opponent_goal.dart";
import "package:footrack_front/models/player_event.dart";
import "package:footrack_front/models/substitute.dart";
import "package:footrack_front/pages/match/domain/live_history.dart";
import "package:footrack_front/pages/match/ui/live_lineup_tab.dart";
import "package:footrack_front/pages/match/ui/minute_editor_dialog.dart";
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
  final LiveUndoHandle _undo = LiveUndoHandle();
  late final TabController _tabs;
  int _playerDrags = 0;
  bool _compactHeader = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _clock.dispose();
    super.dispose();
    _undo.dispose();
  }

  void _onPlayerDragChanged(bool dragging) {
    setState(() {
      _playerDrags += dragging ? 1 : -1;
      if (_playerDrags < 0) _playerDrags = 0;
    });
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

  Future<void> _openEvents(Match match) async {
    final choice = await showDialog<_MatchEventChoice>(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: const Text("Événements"),
          children: [
            _eventOption(
              context,
              icon: Icons.sports_soccer,
              color: Colors.green,
              label: "But",
              choice: _MatchEventChoice.goal,
            ),
            _eventOption(
              context,
              icon: Icons.swap_horiz,
              color: Colors.green,
              label: "Changement",
              choice: _MatchEventChoice.substitution,
            ),
            _eventOption(
              context,
              icon: Icons.sports_soccer,
              color: Colors.red,
              label: "But adverse",
              choice: _MatchEventChoice.opponentGoal,
            ),
            if (match.getScoreOpponent() > 0)
              _eventOption(
                context,
                icon: Icons.remove_circle_outline,
                color: Colors.red,
                label: "Retirer un but adverse",
                choice: _MatchEventChoice.removeOpponentGoal,
              ),
            _eventOption(
              context,
              icon: Icons.assignment,
              color: Colors.blue,
              label: "Feuille de match",
              choice: _MatchEventChoice.sheet,
            ),
          ],
        );
      },
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case _MatchEventChoice.goal:
        _addGoal();
      case _MatchEventChoice.substitution:
        _addSubstitute();
      case _MatchEventChoice.opponentGoal:
        await _addOpponentGoal(match);
      case _MatchEventChoice.removeOpponentGoal:
        await _removeOpponentGoal(match);
      case _MatchEventChoice.sheet:
        _openSquad();
    }
  }

  Future<void> _addOpponentGoal(Match match) {
    final next = match.getScoreOpponent() + 1;
    return _commit(
      LiveChange(
        createOpponentGoal: true,
        opponentGoalMinute: _eventMinute(match),
        opponentScore: next,
      ),
    );
  }

  Future<void> _removeOpponentGoal(Match match) {
    final next = max(0, match.getScoreOpponent() - 1);
    final goals = [...match.getOpponentGoals(ref)]..sort(
        (a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0)
            .compareTo(a.createdAt?.millisecondsSinceEpoch ?? 0),
      );
    final latest = goals.firstOrNull;
    if (latest == null) {
      _updateOpponentGoal(next);
      return Future.value();
    }
    return _commit(
      LiveChange(
        deleteOpponentGoalId: latest.id,
        opponentScore: next,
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
    final stored =
        current == MatchStatusEnum.none && next == MatchStatusEnum.playingSecond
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
    } else if (event is MatchCard) {
      _editMinute(
        title: "Modifier le carton",
        minute: event.getTime(),
        save: (minute) => _patchCardMinute(event.id, minute),
      );
    } else if (event is MatchFoul) {
      _editMinute(
        title: "Modifier la faute",
        minute: event.getTime(),
        save: (minute) => _patchFoulMinute(event.id, minute),
      );
    } else if (event is OpponentGoal) {
      _editMinute(
        title: "Modifier le but adverse",
        minute: event.getTime(),
        save: (minute) => _patchOpponentMinute(event.id, minute),
      );
    }
  }

  Future<void> _editMinute({
    required String title,
    required int? minute,
    required Future<void> Function(int minute) save,
  }) async {
    final next = await showMinuteEditor(
      context,
      title: title,
      minute: minute,
    );
    if (next == null) return;
    await save(next);
  }

  Future<void> _patchCardMinute(String id, int minute) {
    return _commit(
      LiveChange(
        patchCardId: id,
        patchCardMinute: minute,
        patchCardMinuteSet: true,
      ),
    );
  }

  Future<void> _patchFoulMinute(String id, int minute) {
    return _commit(
      LiveChange(
        patchFoulId: id,
        patchFoulMinute: minute,
      ),
    );
  }

  Future<void> _patchOpponentMinute(String id, int minute) {
    return _commit(
      LiveChange(
        patchOpponentGoalId: id,
        patchOpponentGoalMinute: minute,
      ),
    );
  }

  Future<void> _commit(LiveChange change) {
    return ref.read(dbProvider).commitLiveChange(
          ref.read(clubChoseProvider)?.id,
          ref.read(seasonChoseProvider)?.id,
          ref.read(matchChoseProvider)?.id,
          change,
        );
  }

  int? _eventMinute(Match match) {
    final status = match.getStatus();
    return liveEventMinute(
      matchStarted: status != MatchStatusEnum.none,
      storedSeconds: match.getTime() ?? 0,
      segmentStartedAt: status.runsClock ? match.clockAnchor : null,
      clockRunning: status.runsClock,
      now: DateTime.now(),
    );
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
          title: _compactHeader && match != null
              ? _compactTitle(match)
              : Text(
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
                  if (!_compactHeader)
                    Padding(
                      padding:
                          const EdgeInsets.symmetric(vertical: Spacing.xs2),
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
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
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
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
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
                    tabs: const [
                      Tab(text: "Match"),
                      Tab(text: "Historique"),
                      Tab(text: "Résumé"),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabs,
                      physics: _playerDrags > 0
                          ? const NeverScrollableScrollPhysics()
                          : const PageScrollPhysics(),
                      children: [
                        LiveLineupTab(
                          match: match,
                          undoHandle: _undo,
                          clock: _clock,
                          compact: _compactHeader,
                          onPlayerDragChanged: _onPlayerDragChanged,
                          onToggleCompact: () => setState(
                            () => _compactHeader = !_compactHeader,
                          ),
                        ),
                        EventsListPage(
                          events: <PlayerEvent>[
                            ...goals,
                            ...substitutes,
                            ...match.getCards(ref),
                            ...match.getFouls(ref),
                            ...match.getOpponentGoals(ref),
                          ]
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
                        _MatchSummary(match: match),
                      ],
                    ),
                  ),
                  _MatchBar(
                    match: match,
                    undoHandle: _undo,
                    onStart: () => _startOrPauseMatch(match),
                    onStop: () => _halfTimeOrStopMatch(match),
                    onEvents: () => _openEvents(match),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _compactTitle(Match match) {
    return Row(
      children: [
        _matchTimeLabel(match),
        const SizedBox(width: Spacing.s),
        Text(
          "${match.getTotalScoreTeam(ref)} - ${match.getScoreOpponent()}",
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
      ],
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

enum _MatchEventChoice {
  goal,
  substitution,
  opponentGoal,
  removeOpponentGoal,
  sheet,
}

SimpleDialogOption _eventOption(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String label,
  required _MatchEventChoice choice,
}) {
  return SimpleDialogOption(
    onPressed: () => Navigator.pop(context, choice),
    child: Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: Spacing.xs),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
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

String _stopTitle(MatchStatusEnum status) {
  switch (status) {
    case MatchStatusEnum.none:
      return "Mi-temps";
    case MatchStatusEnum.playingFirst:
    case MatchStatusEnum.pausedFirst:
    case MatchStatusEnum.playingSecond:
    case MatchStatusEnum.pausedSecond:
    case MatchStatusEnum.finished:
      return "Fin du match";
  }
}

class _MatchBar extends StatelessWidget {
  const _MatchBar({
    required this.match,
    required this.undoHandle,
    required this.onStart,
    required this.onStop,
    required this.onEvents,
  });

  final Match match;
  final LiveUndoHandle undoHandle;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onEvents;

  @override
  Widget build(BuildContext context) {
    final status = match.getStatus();
    return Material(
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: ValueListenableBuilder<bool>(
            valueListenable: undoHandle.canUndo,
            builder: (context, canUndo, _) {
              return Row(
                children: [
                  _BarButton(
                    icon: status.runsClock ? Icons.pause : Icons.play_arrow,
                    label: _startOrPauseTitle(status),
                    onPressed: statusAfterStartOrPause(status) == null
                        ? null
                        : onStart,
                  ),
                  _BarButton(
                    icon: status == MatchStatusEnum.none
                        ? Icons.timelapse
                        : Icons.stop,
                    label: _stopTitle(status),
                    onPressed: statusAfterHalfTimeOrStop(status) == null
                        ? null
                        : onStop,
                  ),
                  _BarButton(
                    icon: Icons.list_alt,
                    label: "Événements",
                    onPressed: onEvents,
                  ),
                  _BarButton(
                    icon: Icons.undo,
                    label: "Annuler dernière action",
                    onPressed: canUndo ? () => undoHandle.undo?.call() : null,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = enabled
        ? Theme.of(context).colorScheme.onSurface
        : Theme.of(context).disabledColor;
    return Expanded(
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: color,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchSummary extends ConsumerWidget {
  const _MatchSummary({required this.match});

  final Match match;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = match.getGoals(ref);
    final squad = match
        .getSquad(ref)
        .where(
          (player) => player.getPlayer(ref).getRole() == PlayerRoleEnum.player,
        )
        .toList();
    squad.sort((a, b) {
      final aCreated = a.getPlayer(ref)?.createdAt?.millisecondsSinceEpoch;
      final bCreated = b.getPlayer(ref)?.createdAt?.millisecondsSinceEpoch;
      final byDate = (aCreated ?? 1 << 62).compareTo(bCreated ?? 1 << 62);
      if (byDate != 0) return byDate;
      return a.getPlayer(ref).getName().compareTo(b.getPlayer(ref).getName());
    });
    if (squad.isEmpty) {
      return Center(
        child: Text(
          "Aucun joueur",
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return ListView.separated(
      itemCount: squad.length,
      separatorBuilder: (_, __) => Container(
        height: 1,
        color: Colors.black.withAlpha(10),
      ),
      itemBuilder: (context, index) {
        final squadPlayer = squad[index];
        final player = squadPlayer.getPlayer(ref);
        final path = squadPlayer.player?.path;
        final goalCount =
            goals.where((goal) => goal.scorer?.path == path).length;
        final assists = goals
            .where((goal) => !goal.passerPending && goal.passer?.path == path)
            .length;
        final goalLabel = goalCount > 1 ? "buts" : "but";
        final assistLabel = assists > 1 ? "passes" : "passe";
        return ListTile(
          leading: PlayerPhoto(photoUrl: player.getPhotoUrl(), size: 40),
          title: Text(player.getName(defaultValue: "Joueur")),
          subtitle: Text("$goalCount $goalLabel · $assists $assistLabel"),
        );
      },
    );
  }
}
