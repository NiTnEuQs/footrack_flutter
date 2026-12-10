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
import "package:footrack_front/models/extensions/match_card_extension.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/match_foul_extension.dart";
import "package:footrack_front/models/extensions/opponent_extension.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/extensions/season_extension.dart";
import "package:footrack_front/models/extensions/squad_player_extension.dart";
import "package:footrack_front/models/goal.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/models/match_card.dart";
import "package:footrack_front/models/match_foul.dart";
import "package:footrack_front/models/opponent_goal.dart";
import "package:footrack_front/models/player_event.dart";
import "package:footrack_front/models/substitute.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/live_history.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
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
  bool? _compactOverride;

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
    final stored = Duration(
      seconds: storedSecondsForClockChange(
        current: current,
        next: next,
        storedSeconds: match.getTime() ?? 0,
        halfTimeMinutes:
            ref.read(seasonChoseProvider).getPitchFormat().halfLengthMinutes,
      ),
    );
    _clock.sync(
      next,
      stored,
      holdStored: next == MatchStatusEnum.finished,
    );

    final seconds = _clock.current.inSeconds;
    final anchor = _clock.segmentStartedAt;
    final enteringBreak = next == MatchStatusEnum.halfTime;
    match
      ..status = next.name
      ..time = seconds
      ..clockAnchor = anchor;
    if (enteringBreak) match.halfBreakSeconds = seconds;
    ref.read(dbProvider).updateMatchClock(
          ref.read(clubChoseProvider)?.id,
          ref.read(seasonChoseProvider)?.id,
          match.id,
          next.name,
          seconds,
          anchor,
          halfBreakSeconds: enteringBreak ? seconds : null,
        );
    setState(() {});
  }

  void _editEvent(PlayerEvent? event) {
    if (event is Goal) {
      _editGoal(event);
    } else if (event is Substitute) {
      _editSubstitute(event);
    } else if (event is MatchCard) {
      final match = _currentMatch();
      if (match == null) return;
      _editDiscipline(
        match: match,
        title: "Modifier le carton",
        minute: event.getTime(),
        playerPath: event.player?.path,
        playerName: event.getPlayer(ref).getName(defaultValue: "Joueur"),
        save: (edit) => _patchCard(event.id, edit),
      );
    } else if (event is MatchFoul) {
      final match = _currentMatch();
      if (match == null) return;
      _editDiscipline(
        match: match,
        title: "Modifier la faute",
        minute: event.getTime(),
        playerPath: event.player?.path,
        playerName: event.getPlayer(ref).getName(defaultValue: "Joueur"),
        save: (edit) => _patchFoul(event.id, edit),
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

  Match? _currentMatch() {
    final season = ref.read(seasonChoseProvider);
    final matchChose = ref.read(matchChoseProvider);
    return season?.let(
      (it) => ref
          .read(it.matchsProvider)
          .where((match) => match.id == matchChose?.id)
          .firstOrNull,
    );
  }

  List<EventPlayerChoice> _sheetPlayers(
    Match match, {
    String? currentPath,
    String? currentName,
  }) {
    final choices = <EventPlayerChoice>[];
    final seen = <String>{};
    for (final squadPlayer in match.getSquad(ref)) {
      final person = squadPlayer.getPlayer(ref);
      if (person.getRole() != PlayerRoleEnum.player) continue;
      final path = squadPlayer.player?.path;
      if (path == null || path.isEmpty || !seen.add(path)) continue;
      choices.add(
        EventPlayerChoice(
          path: path,
          name: person.getName(defaultValue: "Joueur"),
        ),
      );
    }
    if (currentPath != null &&
        currentPath.isNotEmpty &&
        seen.add(currentPath)) {
      choices.add(
        EventPlayerChoice(
          path: currentPath,
          name: currentName ?? "Joueur",
        ),
      );
    }
    choices.sort((a, b) => a.name.compareTo(b.name));
    return choices;
  }

  Future<void> _editDiscipline({
    required Match match,
    required String title,
    required int? minute,
    required String? playerPath,
    required String? playerName,
    required Future<void> Function(RecordedEventEdit edit) save,
  }) async {
    final edit = await showEventEditor(
      context,
      title: title,
      minute: minute,
      playerPath: playerPath,
      players: _sheetPlayers(
        match,
        currentPath: playerPath,
        currentName: playerName,
      ),
    );
    if (edit == null) return;
    await save(edit);
  }

  Future<void> _patchCard(String id, RecordedEventEdit edit) {
    return _commit(
      LiveChange(
        patchCardId: id,
        patchCardMinute: edit.minute,
        patchCardMinuteSet: true,
        patchCardPlayerPath: edit.playerPath,
      ),
    );
  }

  Future<void> _patchFoul(String id, RecordedEventEdit edit) {
    return _commit(
      LiveChange(
        patchFoulId: id,
        patchFoulMinute: edit.minute,
        patchFoulPlayerPath: edit.playerPath,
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

  bool _isCompact(Match match) {
    final override = _compactOverride;
    if (override == null || override == match.compactPitch) {
      return match.compactPitch;
    }
    return override;
  }

  Future<void> _toggleCompact(Match match) async {
    final next = !_isCompact(match);
    setState(() => _compactOverride = next);
    try {
      await _commit(LiveChange(compactPitch: next));
    } catch (_) {
      if (!mounted) return;
      setState(() => _compactOverride = !next);
    }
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
          title: match != null && _isCompact(match)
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
                  if (!_isCompact(match))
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
                          compact: _isCompact(match),
                          onPlayerDragChanged: _onPlayerDragChanged,
                          onToggleCompact: () => _toggleCompact(match),
                          onOpponentGoal: () => _addOpponentGoal(match),
                        ),
                        EventsListPage(
                          halfBreakSeconds: match.halfBreakSeconds,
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
    final style = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        );
    return Row(
      children: [
        _matchTimeLabel(match, textStyle: style),
        const SizedBox(width: Spacing.s),
        Text(
          "${match.getTotalScoreTeam(ref)} - ${match.getScoreOpponent()}",
          style: style,
        ),
        const SizedBox(width: Spacing.s),
        Flexible(
          child: Text(
            match.getOpponent(ref).getName(defaultValue: "Adversaire"),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }

  Widget _matchTimeLabel(Match match, {TextStyle? textStyle}) {
    final status = match.getStatus();
    if (status == MatchStatusEnum.halfTime ||
        status == MatchStatusEnum.finished) {
      final style = textStyle ??
          Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              );
      return Text(
        status == MatchStatusEnum.finished ? "Match terminé" : "Mi-temps",
        style: style,
      );
    }
    if (status != MatchStatusEnum.none) {
      return MatchElapsedClock(
        controller: _clock,
        status: status,
        baseSeconds: match.getTime() ?? 0,
        segmentStartedAt: status.runsClock ? match.clockAnchor : null,
        textStyle: textStyle,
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
    this.halfBreakSeconds,
    this.onEventTap,
    this.onEventLongPress,
  });

  final List<PlayerEvent> events;

  /// Seconds played when the half-time whistle blew. Null when the break
  /// has not happened. The row is not an undo target.
  final int? halfBreakSeconds;
  final Function(PlayerEvent? event)? onEventTap;
  final Function(PlayerEvent? event)? onEventLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final breakSeconds = halfBreakSeconds;
    final breakIndex = breakSeconds == null
        ? null
        : halfBreakInsertIndex(
            [for (final event in events) event.getTime()],
            halfBreakHistoryMinute(breakSeconds),
          );
    final count = events.length + (breakIndex == null ? 0 : 1);
    return count == 0
        ? Center(
            child: Text(
              "Aucun évènement",
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          )
        : ListView.separated(
            itemCount: count,
            separatorBuilder: (context, index) {
              return Container(
                height: 1,
                color: Colors.black.withAlpha(10),
              );
            },
            itemBuilder: (context, index) {
              if (breakIndex != null && index == breakIndex) {
                return _HalfTimeHistoryTile(
                  minute: halfBreakHistoryMinute(breakSeconds!),
                );
              }
              final eventIndex =
                  breakIndex != null && index > breakIndex ? index - 1 : index;
              var event = events[eventIndex];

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

class _HalfTimeHistoryTile extends StatelessWidget {
  const _HalfTimeHistoryTile({required this.minute});

  final int? minute;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.xs,
        vertical: Spacing.s,
      ),
      child: Row(
        children: [
          const Icon(Icons.timelapse, color: Colors.red),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Mi-temps", style: style),
                  Text("Pause", style: style),
                ],
              ),
            ),
          ),
          if (minute != null) Text("$minute'", style: style),
        ],
      ),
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
    case MatchStatusEnum.halfTime:
    case MatchStatusEnum.finished:
      return "Temps mort";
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
                    icon: halfTimeOrStopLabel(status) == "Fin du match"
                        ? Icons.stop
                        : Icons.timelapse,
                    label: halfTimeOrStopLabel(status),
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

enum _SummaryColumn { player, goals, assists, fouls, blue, yellow, red }

class _SummaryRow {
  const _SummaryRow({
    required this.name,
    required this.photoUrl,
    required this.goals,
    required this.assists,
    required this.fouls,
    required this.blue,
    required this.yellow,
    required this.red,
  });

  final String name;
  final String? photoUrl;
  final int goals;
  final int assists;
  final int fouls;
  final int blue;
  final int yellow;
  final int red;

  int valueOf(_SummaryColumn column) {
    switch (column) {
      case _SummaryColumn.player:
        return 0;
      case _SummaryColumn.goals:
        return goals;
      case _SummaryColumn.assists:
        return assists;
      case _SummaryColumn.fouls:
        return fouls;
      case _SummaryColumn.blue:
        return blue;
      case _SummaryColumn.yellow:
        return yellow;
      case _SummaryColumn.red:
        return red;
    }
  }
}

class _MatchSummary extends ConsumerStatefulWidget {
  const _MatchSummary({required this.match});

  final Match match;

  @override
  ConsumerState<_MatchSummary> createState() => _MatchSummaryState();
}

class _MatchSummaryState extends ConsumerState<_MatchSummary> {
  _SummaryColumn _column = _SummaryColumn.goals;
  bool _ascending = false;

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final goals = match.getGoals(ref);
    final fouls = match.getFouls(ref);
    final cards = match.getCards(ref);
    final futsal =
        ref.watch(seasonChoseProvider).getPitchFormat() == PitchFormat.futsal;
    final columns = <_SummaryColumn>[
      _SummaryColumn.player,
      _SummaryColumn.goals,
      _SummaryColumn.assists,
      _SummaryColumn.fouls,
      if (futsal) _SummaryColumn.blue,
      _SummaryColumn.yellow,
      _SummaryColumn.red,
    ];
    final rows = match
        .getSquad(ref)
        .where(
          (player) => player.getPlayer(ref).getRole() == PlayerRoleEnum.player,
        )
        .map((squadPlayer) {
      final player = squadPlayer.getPlayer(ref);
      final path = squadPlayer.player?.path;
      final ownCards = countCards([
        for (final card in cards)
          if (card.player?.path == path)
            if (cardColorFromStorage(card.color) case final color?) color,
      ]);
      return _SummaryRow(
        name: player.getName(defaultValue: "Joueur"),
        photoUrl: player.getPhotoUrl(),
        goals: goals.where((goal) => goal.scorer?.path == path).length,
        assists: goals
            .where((goal) => !goal.passerPending && goal.passer?.path == path)
            .length,
        fouls: fouls.where((foul) => foul.player?.path == path).length,
        blue: ownCards.blue,
        yellow: ownCards.yellow,
        red: ownCards.red,
      );
    }).toList();
    rows.sort((a, b) {
      final primary = _column == _SummaryColumn.player
          ? a.name.compareTo(b.name)
          : a.valueOf(_column).compareTo(b.valueOf(_column));
      final directed = _ascending ? primary : -primary;
      if (directed != 0) return directed;
      return a.name.compareTo(b.name);
    });
    if (rows.isEmpty) {
      return Center(
        child: Text(
          "Aucun joueur",
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    final statColumns = columns.sublist(1);
    final sortingPlayer = _column == _SummaryColumn.player;
    final statSort = statColumns.indexOf(_column);
    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DataTable(
            showCheckboxColumn: false,
            sortColumnIndex: sortingPlayer ? 0 : null,
            sortAscending: _ascending,
            headingRowHeight: 40,
            dataRowMinHeight: 56,
            dataRowMaxHeight: 56,
            horizontalMargin: 12,
            columnSpacing: 12,
            columns: [
              DataColumn(
                label: const Text("Joueur"),
                onSort: (_, ascending) {
                  setState(() {
                    _column = _SummaryColumn.player;
                    _ascending = ascending;
                  });
                },
              ),
            ],
            rows: [
              for (final row in rows)
                DataRow(
                  cells: [
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlayerPhoto(photoUrl: row.photoUrl, size: 32),
                          const SizedBox(width: Spacing.xs),
                          SizedBox(
                            width: 120,
                            child: Text(
                              row.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                showCheckboxColumn: false,
                sortColumnIndex: statSort < 0 ? null : statSort,
                sortAscending: _ascending,
                headingRowHeight: 40,
                dataRowMinHeight: 56,
                dataRowMaxHeight: 56,
                horizontalMargin: 12,
                columnSpacing: 16,
                columns: [
                  for (final column in statColumns)
                    DataColumn(
                      label: Text(_columnLabel(column)),
                      numeric: true,
                      onSort: (index, ascending) {
                        setState(() {
                          _column = statColumns[index];
                          _ascending = ascending;
                        });
                      },
                    ),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(
                      cells: [
                        for (final column in statColumns)
                          DataCell(Text("${row.valueOf(column)}")),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _columnLabel(_SummaryColumn column) {
  switch (column) {
    case _SummaryColumn.player:
      return "Joueur";
    case _SummaryColumn.goals:
      return "Buts";
    case _SummaryColumn.assists:
      return "Passes";
    case _SummaryColumn.fouls:
      return "Fautes";
    case _SummaryColumn.blue:
      return "Bleus";
    case _SummaryColumn.yellow:
      return "Jaunes";
    case _SummaryColumn.red:
      return "Rouges";
  }
}
