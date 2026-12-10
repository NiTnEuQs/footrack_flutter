import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/components/alert_squad_player.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/database/live_change.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/enums/player_roles_enum.dart";
import "package:footrack_front/components/player_photo.dart";
import "package:footrack_front/models/extensions/goal_extension.dart";
import "package:footrack_front/models/extensions/match_card_extension.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/match_foul_extension.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/extensions/season_extension.dart";
import "package:footrack_front/models/extensions/squad_player_extension.dart";
import "package:footrack_front/models/extensions/substitute_extension.dart";
import "package:footrack_front/models/goal.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/models/match_card.dart";
import "package:footrack_front/models/match_foul.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/models/squad_player.dart";
import "package:footrack_front/models/substitute.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/live_history.dart";
import "package:footrack_front/pages/match/domain/live_lineup.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/ui/pitch_board.dart";
import "package:footrack_front/pages/match/ui/player_action_dialog.dart";

/// Published by the live tab so the shared match bar can undo the latest action.
class LiveUndoHandle {
  final canUndo = ValueNotifier<bool>(false);
  Future<void> Function()? undo;

  void publish({
    required bool canUndo,
    required Future<void> Function()? undo,
  }) {
    this.undo = undo;
    if (this.canUndo.value != canUndo) {
      this.canUndo.value = canUndo;
    }
  }

  void dispose() {
    canUndo.dispose();
  }
}

class LiveLineupTab extends ConsumerStatefulWidget {
  const LiveLineupTab({
    super.key,
    required this.match,
    required this.undoHandle,
    this.onPlayerDragChanged,
  });

  final Match match;
  final LiveUndoHandle undoHandle;
  final ValueChanged<bool>? onPlayerDragChanged;

  @override
  ConsumerState<LiveLineupTab> createState() => _LiveLineupTabState();
}

class _LiveLineupTabState extends ConsumerState<LiveLineupTab>
    with AutomaticKeepAliveClientMixin {
  final List<StoredPlacement> _placements = [];
  final List<StoredCard> _localCards = [];
  final List<StoredFoul> _localFouls = [];
  final Set<String> _hiddenCards = {};
  final Set<String> _hiddenFouls = {};
  final Set<String> _pendingSentOff = {};
  Map<String, int>? _optimisticSlots;
  String? _optimisticFormation;
  bool _busy = false;
  bool _sidewaysPitch = false;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final squad = _squad(watch: true);
    final goals = _goals(watch: true);
    final subs = _subs(watch: true);
    final cards = _mergedCards(_cardDocs(watch: true));
    final fouls = _mergedFouls(_foulDocs(watch: true));
    final format = _format(watch: true);
    final sheet = _sheetOf(squad, format);
    final marks = slotsOf(sheet.formation);
    final pending = _pendingGoal(goals);
    final cardColors = <String, List<CardColor>>{};
    final sentOff = sentOffPlayerIds(cards);
    for (final card in cards) {
      cardColors.putIfAbsent(card.playerId, () => []).add(card.color);
    }

    String nameOf(String playerId) => _nameOf(playerId, squad, goals, subs);
    int goalsOf(String playerId) =>
        goals.where((goal) => goal.scorer?.path == playerId).length;
    int assistsOf(String playerId) => goals
        .where((goal) => !goal.passerPending && goal.passer?.path == playerId)
        .length;

    final playersBySlot = <int, PitchPlayer>{};
    sheet.slots.forEach((playerId, slot) {
      playersBySlot[slot] = PitchPlayer(
        id: playerId,
        name: nameOf(playerId),
        goalkeeper: slot == 0,
        photoUrl: _photoOf(playerId, squad),
        cards: cardColors[playerId] ?? const [],
        goals: goalsOf(playerId),
        assists: assistsOf(playerId),
      );
    });

    final bench = <PitchPlayer>[
      for (final player in squad)
        if (player.player?.path != null &&
            !sheet.slots.containsKey(player.player!.path))
          PitchPlayer(
            id: player.player!.path,
            name: nameOf(player.player!.path),
            goalkeeper: false,
            photoUrl: _photoOf(player.player!.path, squad),
            cards: cardColors[player.player!.path] ?? const [],
            goals: goalsOf(player.player!.path),
            assists: assistsOf(player.player!.path),
            sentOff: sentOff.contains(player.player!.path),
          ),
    ];

    final history = buildLiveHistory(
      goals: [
        for (final goal in goals)
          StoredGoal(
            id: goal.id,
            scorerId: goal.scorer?.path,
            passerId: goal.passer?.path,
            passerPending: goal.passerPending,
            minute: goal.getTime(),
            createdAtMillis: goal.createdAt?.millisecondsSinceEpoch ?? 0,
            updatedAtMillis: goal.updatedAt?.millisecondsSinceEpoch ?? 0,
          ),
      ],
      subs: [
        for (final sub in subs)
          StoredSub(
            id: sub.id,
            playerInId: sub.playerIn?.path ?? "",
            playerOutId: sub.playerOut?.path ?? "",
            minute: sub.getTime(),
            createdAtMillis: sub.createdAt?.millisecondsSinceEpoch ??
                (sub.getTime() ?? 0) * 60000,
          ),
      ],
      placements: _placements,
      cards: cards,
      fouls: fouls,
      name: nameOf,
    );

    final enabled = !_busy;
    widget.undoHandle.undo =
        !enabled || history.isEmpty ? null : () => _undo(history.first);
    _scheduleCanUndo(enabled && history.isNotEmpty);

    return Column(
      children: [
        _TacticsBar(
          format: sheet.format,
          formation: sheet.formation,
          enabled: enabled,
          onFormation: _onFormation,
        ),
        if (pending != null)
          _PasserBar(
            scorer: nameOf(pending.scorer?.path ?? ""),
            enabled: enabled,
            onNoPasser: () => _assignPasser(pending, null),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.xs,
              Spacing.xs2,
              Spacing.xs,
              Spacing.xs2,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: RotatedBox(
                    quarterTurns: _sidewaysPitch ? 1 : 0,
                    child: PitchBoard(
                      slots: marks,
                      playersBySlot: playersBySlot,
                      highlightedPlayerId: pending?.scorer?.path,
                      onTapPlayer:
                          enabled ? (id) => _onTapPlayer(id, pending) : (_) {},
                      onDropOnPlayer: enabled ? _onDropOnPlayer : (_, __) {},
                      onDropOnSlot: enabled ? _onDropOnSlot : (_, __) {},
                      onDragChanged: widget.onPlayerDragChanged,
                    ),
                  ),
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: _PitchOrientationButton(
                    sideways: _sidewaysPitch,
                    onPressed: () =>
                        setState(() => _sidewaysPitch = !_sidewaysPitch),
                  ),
                ),
              ],
            ),
          ),
        ),
        _BenchBar(
          players: bench,
          enabled: enabled,
          onDropOnBench: _onDropOnBench,
          onDropOnPlayer: _onDropOnPlayer,
          onTapPlayer:
              enabled ? (id) => _onTapPlayer(id, pending, bench: true) : null,
          onAddPlayer: enabled ? _addSquadPlayer : null,
          onDragChanged: widget.onPlayerDragChanged,
        ),
      ],
    );
  }

  void _scheduleCanUndo(bool canUndo) {
    if (widget.undoHandle.canUndo.value == canUndo) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.undoHandle.canUndo.value == canUndo) return;
      widget.undoHandle.canUndo.value = canUndo;
    });
  }

  List<SquadPlayer> _squad({required bool watch}) {
    final squad = watch
        ? widget.match.getSquad(ref)
        : ref.read(widget.match.squadProvider);
    return squad
        .where((player) => _isFieldPlayer(player, watch: watch))
        .toList();
  }

  List<Goal> _goals({required bool watch}) {
    return watch
        ? widget.match.getGoals(ref)
        : ref.read(widget.match.goalsProvider);
  }

  List<Substitute> _subs({required bool watch}) {
    return watch
        ? widget.match.getSubstitutes(ref)
        : ref.read(widget.match.substitutesProvider);
  }

  List<MatchCard> _cardDocs({required bool watch}) {
    return watch
        ? widget.match.getCards(ref)
        : ref.read(widget.match.cardsProvider);
  }

  List<MatchFoul> _foulDocs({required bool watch}) {
    return watch
        ? widget.match.getFouls(ref)
        : ref.read(widget.match.foulsProvider);
  }

  PitchFormat _format({required bool watch}) {
    final season =
        watch ? ref.watch(seasonChoseProvider) : ref.read(seasonChoseProvider);
    return season.getPitchFormat();
  }

  bool _isFieldPlayer(SquadPlayer squadPlayer, {required bool watch}) {
    final player = watch
        ? squadPlayer.getPlayer(ref)
        : ref.read(squadPlayer.playerProvider);
    return player.getRole() == PlayerRoleEnum.player;
  }

  _LineupSheet _sheetOf(List<SquadPlayer> squad, PitchFormat format) {
    final formation = formationFor(
      format,
      _optimisticFormation ?? widget.match.formation,
    );
    final squadIdByPlayerPath = <String, String>{};
    final raw = <String, int>{};
    for (final player in squad) {
      final path = player.player?.path;
      if (path == null || path.isEmpty) continue;
      squadIdByPlayerPath[path] = player.id;
      final slot = player.slot;
      if (slot != null) raw[path] = slot;
    }
    final stored = normalizeSlots(raw, formation.playersOnField);
    return _LineupSheet(
      format: format,
      formation: formation,
      slots: _visibleSlots(stored),
      squadIdByPlayerPath: squadIdByPlayerPath,
    );
  }

  Map<String, int> _visibleSlots(Map<String, int> stored) {
    final optimistic = _optimisticSlots;
    if (optimistic == null) return stored;
    final formationSynced = _optimisticFormation == null ||
        _optimisticFormation == widget.match.formation;
    if (_sameSlots(stored, optimistic) && formationSynced) {
      _optimisticSlots = null;
      _optimisticFormation = null;
      return stored;
    }
    return optimistic;
  }

  bool _sameSlots(Map<String, int> left, Map<String, int> right) {
    if (left.length != right.length) return false;
    for (final entry in left.entries) {
      if (right[entry.key] != entry.value) return false;
    }
    return true;
  }

  void _showSlots(Map<String, int> slots) {
    if (!mounted) return;
    setState(() => _optimisticSlots = Map<String, int>.of(slots));
  }

  void _showFormation(String formationId) {
    if (!mounted) return;
    setState(() => _optimisticFormation = formationId);
  }

  List<StoredCard> _mergedCards(List<MatchCard> docs) {
    final remote = _storedCards(docs);
    final remoteIds = remote.map((card) => card.id).toSet();
    _localCards.removeWhere((card) => remoteIds.contains(card.id));
    _hiddenCards.removeWhere(
      (id) =>
          !remoteIds.contains(id) && !_localCards.any((card) => card.id == id),
    );
    final merged = <StoredCard>[
      for (final card in remote)
        if (!_hiddenCards.contains(card.id)) card,
      for (final card in _localCards)
        if (!_hiddenCards.contains(card.id)) card,
    ]..sort((a, b) => a.createdAtMillis.compareTo(b.createdAtMillis));
    return merged;
  }

  List<StoredFoul> _mergedFouls(List<MatchFoul> docs) {
    final remote = _storedFouls(docs);
    final remoteIds = remote.map((foul) => foul.id).toSet();
    _localFouls.removeWhere((foul) => remoteIds.contains(foul.id));
    _hiddenFouls.removeWhere(
      (id) =>
          !remoteIds.contains(id) && !_localFouls.any((foul) => foul.id == id),
    );
    return <StoredFoul>[
      for (final foul in remote)
        if (!_hiddenFouls.contains(foul.id)) foul,
      for (final foul in _localFouls)
        if (!_hiddenFouls.contains(foul.id)) foul,
    ];
  }

  List<StoredCard> _storedCards(List<MatchCard> docs) {
    final cards = <StoredCard>[];
    for (final card in docs) {
      final playerId = card.player?.path;
      final color = cardColorFromStorage(card.color);
      if (playerId == null || playerId.isEmpty || color == null) continue;
      cards.add(
        StoredCard(
          id: card.id,
          playerId: playerId,
          color: color,
          minute: card.getTime(),
          createdAtMillis: card.createdAt?.millisecondsSinceEpoch ?? 0,
          sentOff: card.sentOff,
          slotBefore: card.slotBefore,
        ),
      );
    }
    return cards;
  }

  List<StoredFoul> _storedFouls(List<MatchFoul> docs) {
    final fouls = <StoredFoul>[];
    for (final foul in docs) {
      final playerId = foul.player?.path;
      if (playerId == null || playerId.isEmpty) continue;
      fouls.add(
        StoredFoul(
          id: foul.id,
          playerId: playerId,
          minute: foul.getTime(),
          createdAtMillis: foul.createdAt?.millisecondsSinceEpoch ?? 0,
        ),
      );
    }
    return fouls;
  }

  String? _photoOf(String playerId, List<SquadPlayer> squad) {
    for (final player in squad) {
      if (player.player?.path == playerId) {
        return player.getPlayer(ref).getPhotoUrl();
      }
    }
    return null;
  }

  String _nameOf(
    String playerId,
    List<SquadPlayer> squad,
    List<Goal> goals,
    List<Substitute> subs,
  ) {
    for (final player in squad) {
      if (player.player?.path == playerId) {
        return player.getPlayer(ref).getName();
      }
    }
    for (final goal in goals) {
      final scorerName =
          _named(goal.scorer?.path, playerId, goal.getScorer(ref));
      if (scorerName != null) return scorerName;
      final passerName =
          _named(goal.passer?.path, playerId, goal.getPasser(ref));
      if (passerName != null) return passerName;
    }
    for (final sub in subs) {
      final incoming =
          _named(sub.playerIn?.path, playerId, sub.getPlayerIn(ref));
      if (incoming != null) return incoming;
      final outgoing =
          _named(sub.playerOut?.path, playerId, sub.getPlayerOut(ref));
      if (outgoing != null) return outgoing;
    }
    for (final card in _cardDocs(watch: false)) {
      if (card.player?.path != playerId) continue;
      final named = card.getPlayer(ref).getName();
      if (named.trim().isNotEmpty) return named;
    }
    for (final foul in _foulDocs(watch: false)) {
      if (foul.player?.path != playerId) continue;
      final named = foul.getPlayer(ref).getName();
      if (named.trim().isNotEmpty) return named;
    }
    return "";
  }

  String? _named(String? path, String playerId, Player? player) {
    if (path != playerId || player == null) return null;
    return player.getName();
  }

  Goal? _pendingGoal(List<Goal> goals) {
    Goal? pending;
    var latest = -1;
    for (final goal in goals) {
      if (!goal.passerPending || goal.scorer == null) continue;
      final at = goal.createdAt?.millisecondsSinceEpoch ?? 0;
      if (pending == null || at >= latest) {
        pending = goal;
        latest = at;
      }
    }
    return pending;
  }

  int? _minute() {
    final match = widget.match;
    final status = match.getStatus();
    return liveEventMinute(
      matchStarted: status != MatchStatusEnum.none,
      storedSeconds: match.getTime() ?? 0,
      segmentStartedAt: status.runsClock ? match.clockAnchor : null,
      clockRunning: status.runsClock,
      now: DateTime.now(),
    );
  }

  Set<String> _lockedIds() {
    return {
      ...sentOffPlayerIds(_mergedCards(_cardDocs(watch: false))),
      ..._pendingSentOff,
    };
  }

  Future<void> _onTapPlayer(
    String playerId,
    Goal? pending, {
    bool bench = false,
  }) async {
    if (pending != null) {
      if (pending.scorer?.path == playerId) return;
      await _assignPasser(pending, playerId);
      return;
    }
    if (!bench && _lockedIds().contains(playerId)) return;
    final squad = _squad(watch: false);
    final action = await showPlayerActions(
      context,
      name: _nameOf(playerId, squad, _goals(watch: false), _subs(watch: false)),
      photoUrl: _photoOf(playerId, squad),
      format: _format(watch: false),
      allowRemove: bench,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case GoalAction():
        await _score(playerId);
      case FoulAction():
        await _recordFoul(playerId);
      case CardAction(:final color):
        await _recordCard(playerId, color);
      case RemoveFromSheetAction():
        if (bench) await _removeFromSheet(playerId);
    }
  }

  Future<void> _removeFromSheet(String playerPath) async {
    SquadPlayer? target;
    for (final player in _squad(watch: false)) {
      if (player.player?.path == playerPath) {
        target = player;
        break;
      }
    }
    if (target == null) return;
    try {
      final removed = await ref.read(dbProvider).removeSquadPlayer(
            ref.read(clubChoseProvider)?.id,
            ref.read(seasonChoseProvider)?.id,
            widget.match.id,
            target.id,
          );
      if (!removed && mounted) _toast("Impossible de retirer le joueur");
    } catch (_) {
      if (mounted) _toast("Impossible de retirer le joueur");
    }
  }

  void _addSquadPlayer() {
    showDialog<void>(
      context: context,
      builder: (_) => const AlertSquadPlayer(),
    );
  }

  Future<void> _onDropOnPlayer(String draggedId, String targetId) async {
    final squad = _squad(watch: false);
    final sheet = _sheetOf(squad, _format(watch: false));
    await _apply(
      planDropOnPlayer(
        slots: sheet.slots,
        draggedId: draggedId,
        targetId: targetId,
        lockedIds: _lockedIds(),
      ),
    );
  }

  Future<void> _onDropOnSlot(String draggedId, int slotIndex) async {
    final squad = _squad(watch: false);
    final sheet = _sheetOf(squad, _format(watch: false));
    await _apply(
      planDropOnSlot(
        slots: sheet.slots,
        draggedId: draggedId,
        slotIndex: slotIndex,
        fieldSize: sheet.formation.playersOnField,
        lockedIds: _lockedIds(),
      ),
    );
  }

  Future<void> _onDropOnBench(String draggedId) async {
    final squad = _squad(watch: false);
    final sheet = _sheetOf(squad, _format(watch: false));
    await _apply(
      planDropOnBench(
        slots: sheet.slots,
        draggedId: draggedId,
        lockedIds: _lockedIds(),
      ),
    );
  }

  Future<void> _apply(DropPlan plan) async {
    switch (plan) {
      case IgnoredDrop():
        return;
      case SubstitutionDrop(:final substitution):
        await _commitSubstitution(substitution);
      case PlacementDrop(:final placement):
        await _commitPlacement(placement);
    }
  }

  Future<void> _onFormation(FormationSpec formation) async {
    final sheet = _sheetOf(_squad(watch: false), _format(watch: false));
    if (formation.id == sheet.formation.id) return;
    _showFormation(formation.id);
    final saved = await _run(
      () => _send(LiveChange(formation: formation.id)),
    );
    if (saved == null) _showFormation(sheet.formation.id);
  }

  Future<void> _score(String scorerPath) async {
    if (_pendingGoal(_goals(watch: false)) != null) return;
    await _run(
      () => _send(
        LiveChange(
          createGoal: true,
          scorerPath: scorerPath,
          goalMinute: _minute(),
        ),
      ),
    );
  }

  Future<void> _assignPasser(Goal goal, String? passerPath) async {
    if (passerPath != null && passerPath == goal.scorer?.path) return;
    await _run(
      () => _send(
        LiveChange(
          patchGoalId: goal.id,
          patchPasserPending: false,
          patchPasserPath: passerPath,
          clearPasser: passerPath == null,
        ),
      ),
    );
  }

  Future<void> _recordCard(String playerId, CardColor color) async {
    final squad = _squad(watch: false);
    final sheet = _sheetOf(squad, _format(watch: false));
    final existing = colorsOf(_mergedCards(_cardDocs(watch: false)), playerId);
    final decision = planCard(
      slots: sheet.slots,
      playerId: playerId,
      color: color,
      existingColors: existing,
    );
    if (decision.sentOff) {
      _showSlots(decision.slots);
      setState(() => _pendingSentOff.add(playerId));
    }
    final minute = _minute();
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: decision.sentOff ? _writes(sheet, decision.slots) : const {},
          createCard: true,
          cardPlayerPath: playerId,
          cardColor: color.storageValue,
          cardMinute: minute,
          cardSentOff: decision.sentOff,
          cardSlotBefore: decision.slotBefore,
        ),
      ),
    );
    if (saved == null) {
      if (decision.sentOff) {
        _showSlots(sheet.slots);
        setState(() => _pendingSentOff.remove(playerId));
      }
      return;
    }
    final cardId = saved.cardId;
    if (cardId == null || !mounted) return;
    setState(() {
      _pendingSentOff.remove(playerId);
      _localCards.add(
        StoredCard(
          id: cardId,
          playerId: playerId,
          color: color,
          minute: minute,
          createdAtMillis: DateTime.now().millisecondsSinceEpoch,
          sentOff: decision.sentOff,
          slotBefore: decision.slotBefore,
        ),
      );
    });
  }

  Future<void> _recordFoul(String playerId) async {
    final minute = _minute();
    final saved = await _run(
      () => _send(
        LiveChange(
          createFoul: true,
          foulPlayerPath: playerId,
          foulMinute: minute,
        ),
      ),
    );
    final foulId = saved?.foulId;
    if (foulId == null || !mounted) return;
    setState(() {
      _localFouls.add(
        StoredFoul(
          id: foulId,
          playerId: playerId,
          minute: minute,
          createdAtMillis: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
  }

  Future<void> _commitSubstitution(SubstitutionPlan plan) async {
    final sheet = _sheetOf(_squad(watch: false), _format(watch: false));
    _showSlots(plan.slots);
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: _writes(sheet, plan.slots),
          createSubstitute: true,
          playerInPath: plan.playerInId,
          playerOutPath: plan.playerOutId,
          substituteMinute: _minute(),
        ),
      ),
    );
    if (saved == null) _showSlots(sheet.slots);
  }

  Future<void> _commitPlacement(PlacementPlan plan) async {
    final sheet = _sheetOf(_squad(watch: false), _format(watch: false));
    _showSlots(plan.slots);
    final saved = await _run(
      () => _send(
        LiveChange(slots: _writes(sheet, plan.slots)),
      ),
    );
    if (saved == null) {
      _showSlots(sheet.slots);
      return;
    }
    if (plan.moves.isEmpty || !mounted) return;
    final now = DateTime.now();
    setState(() {
      _placements.add(
        StoredPlacement(
          id: now.microsecondsSinceEpoch.toString(),
          moves: plan.moves,
          sortMillis: now.millisecondsSinceEpoch,
          minute: _minute(),
        ),
      );
    });
  }

  Future<void> _undo(HistoryRow row) async {
    switch (row.kind) {
      case HistoryKind.goal:
        final goalId = row.goalId;
        if (goalId == null) return;
        await _run(() => _send(LiveChange(deleteGoalId: goalId)));
      case HistoryKind.passer:
        final goalId = row.goalId;
        if (goalId == null) return;
        await _run(
          () => _send(
            LiveChange(
              patchGoalId: goalId,
              patchPasserPending: true,
              clearPasser: true,
            ),
          ),
        );
      case HistoryKind.substitution:
        final playerInId = row.playerInId;
        final playerOutId = row.playerOutId;
        final substituteId = row.substituteId;
        if (playerInId == null || playerOutId == null || substituteId == null) {
          return;
        }
        final sheet = _sheetOf(_squad(watch: false), _format(watch: false));
        final next = undoSubstitution(sheet.slots, playerInId, playerOutId);
        _showSlots(next);
        final saved = await _run(
          () => _send(
            LiveChange(
              slots: _writes(sheet, next),
              deleteSubstituteId: substituteId,
            ),
          ),
        );
        if (saved == null) _showSlots(sheet.slots);
      case HistoryKind.placement:
        final placementId = row.placementId;
        if (placementId == null) return;
        await _undoPlacement(placementId);
      case HistoryKind.card:
        final cardId = row.cardId;
        if (cardId == null) return;
        await _undoCard(cardId);
      case HistoryKind.foul:
        final foulId = row.foulId;
        if (foulId == null) return;
        await _undoFoul(foulId);
    }
  }

  Future<void> _undoCard(String cardId) async {
    final card = _cardById(cardId);
    if (card == null) return;
    final sheet = _sheetOf(_squad(watch: false), _format(watch: false));
    final next = lineupAfterCardUndo(
      slots: sheet.slots,
      playerId: card.playerId,
      sentOff: card.sentOff,
      slotBefore: card.slotBefore,
    );
    if (card.sentOff) _showSlots(next);
    setState(() => _hiddenCards.add(cardId));
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: card.sentOff ? _writes(sheet, next) : const {},
          deleteCardId: cardId,
        ),
      ),
    );
    if (saved != null) return;
    if (!mounted) return;
    setState(() => _hiddenCards.remove(cardId));
    if (card.sentOff) _showSlots(sheet.slots);
  }

  StoredCard? _cardById(String cardId) {
    for (final card in _localCards) {
      if (card.id == cardId) return card;
    }
    for (final card in _storedCards(_cardDocs(watch: false))) {
      if (card.id == cardId) return card;
    }
    return null;
  }

  Future<void> _undoFoul(String foulId) async {
    setState(() => _hiddenFouls.add(foulId));
    final saved = await _run(() => _send(LiveChange(deleteFoulId: foulId)));
    if (saved != null || !mounted) return;
    setState(() => _hiddenFouls.remove(foulId));
  }

  Future<void> _undoPlacement(String placementId) async {
    final placement =
        _placements.where((item) => item.id == placementId).firstOrNull;
    if (placement == null) return;
    final sheet = _sheetOf(_squad(watch: false), _format(watch: false));
    final next = undoMoves(sheet.slots, placement.moves);
    _showSlots(next);
    final saved = await _run(
      () => _send(LiveChange(slots: _writes(sheet, next))),
    );
    if (saved == null || !mounted) {
      if (saved == null) _showSlots(sheet.slots);
      return;
    }
    setState(() {
      _placements.removeWhere((item) => item.id == placementId);
    });
  }

  Map<String, int?> _writes(_LineupSheet sheet, Map<String, int> slots) {
    return slotWrites(
      squadIdByPlayerPath: sheet.squadIdByPlayerPath,
      nextByPlayerPath: slots,
    );
  }

  Future<LiveChangeResult?> _send(LiveChange change) {
    return ref.read(dbProvider).commitLiveChange(
          ref.read(clubChoseProvider)?.id,
          ref.read(seasonChoseProvider)?.id,
          widget.match.id,
          change,
        );
  }

  /// Returns the write when it was accepted. Shows a snackbar on failure.
  Future<LiveChangeResult?> _run(
      Future<LiveChangeResult?> Function() send) async {
    if (_busy) return null;
    setState(() => _busy = true);
    try {
      final result = await send();
      if (!mounted) return null;
      if (result == null) {
        _toast("Impossible d'enregistrer l'action");
        return null;
      }
      return result;
    } catch (_) {
      if (mounted) _toast("Impossible d'enregistrer l'action");
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _LineupSheet {
  const _LineupSheet({
    required this.format,
    required this.formation,
    required this.slots,
    required this.squadIdByPlayerPath,
  });

  final PitchFormat format;
  final FormationSpec formation;
  final Map<String, int> slots;
  final Map<String, String> squadIdByPlayerPath;
}

class _TacticsBar extends StatelessWidget {
  const _TacticsBar({
    required this.format,
    required this.formation,
    required this.enabled,
    required this.onFormation,
  });

  final PitchFormat format;
  final FormationSpec formation;
  final bool enabled;
  final ValueChanged<FormationSpec> onFormation;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(Spacing.xs, Spacing.xs2, Spacing.xs, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in formationsFor(format))
                  Padding(
                    padding: const EdgeInsets.only(right: Spacing.xs),
                    child: ChoiceChip(
                      label: Text(item.id),
                      selected: item.id == formation.id,
                      onSelected: !enabled
                          ? null
                          : (selected) {
                              if (selected) onFormation(item);
                            },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PasserBar extends StatelessWidget {
  const _PasserBar({
    required this.scorer,
    required this.enabled,
    required this.onNoPasser,
  });

  final String scorer;
  final bool enabled;
  final VoidCallback onNoPasser;

  @override
  Widget build(BuildContext context) {
    final label = scorer.trim().isEmpty ? "Joueur" : scorer;
    return Material(
      color: const Color(0xFFF9A825),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.xs,
          vertical: Spacing.xs2,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                "Passeur pour $label ?",
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: Spacing.xs),
            FilledButton(
              onPressed: enabled ? onNoPasser : null,
              child: const Text("Pas de passeur"),
            ),
          ],
        ),
      ),
    );
  }
}

class _BenchBar extends StatelessWidget {
  const _BenchBar({
    required this.players,
    required this.enabled,
    required this.onDropOnBench,
    required this.onDropOnPlayer,
    required this.onTapPlayer,
    required this.onAddPlayer,
    required this.onDragChanged,
  });

  final List<PitchPlayer> players;
  final bool enabled;
  final ValueChanged<String> onDropOnBench;
  final void Function(String draggedId, String targetId) onDropOnPlayer;
  final ValueChanged<String>? onTapPlayer;
  final VoidCallback? onAddPlayer;
  final ValueChanged<bool>? onDragChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: Row(
        children: [
          DragTarget<String>(
            onWillAcceptWithDetails: (_) => enabled,
            onAcceptWithDetails: (details) => onDropOnBench(details.data),
            builder: (context, candidate, rejected) {
              final hot = candidate.isNotEmpty;
              return Container(
                width: 56,
                margin: const EdgeInsets.only(left: Spacing.xs),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: hot
                      ? Theme.of(context).colorScheme.primaryContainer
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: hot
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).dividerColor,
                  ),
                ),
                child: const Text(
                  "Banc",
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              );
            },
          ),
          IconButton(
            tooltip: "Ajouter un joueur",
            onPressed: onAddPlayer,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.person_add),
          ),
          Expanded(
            child: players.isEmpty
                ? Center(
                    child: Text(
                      "Banc vide",
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
                    itemCount: players.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: Spacing.xs),
                    itemBuilder: (context, index) {
                      final player = players[index];
                      return _BenchChip(
                        player: player,
                        enabled: enabled && !player.sentOff,
                        onTap: onTapPlayer == null
                            ? null
                            : () => onTapPlayer!(player.id),
                        onDragChanged: onDragChanged,
                        onDrop: (draggedId) =>
                            onDropOnPlayer(draggedId, player.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _BenchChip extends StatelessWidget {
  const _BenchChip({
    required this.player,
    required this.enabled,
    required this.onDrop,
    required this.onTap,
    required this.onDragChanged,
  });

  final PitchPlayer player;
  final bool enabled;
  final ValueChanged<String> onDrop;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onDragChanged;

  @override
  Widget build(BuildContext context) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          enabled && details.data != player.id,
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidate, rejected) {
        return Draggable<String>(
          data: player.id,
          maxSimultaneousDrags: enabled ? 1 : 0,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          onDragStarted: () => onDragChanged?.call(true),
          onDragEnd: (_) => onDragChanged?.call(false),
          feedback: _BenchLabel(player: player, lifting: true),
          childWhenDragging: Opacity(
            opacity: 0.3,
            child: _BenchLabel(player: player),
          ),
          child: GestureDetector(
            onTap: onTap,
            child: _BenchLabel(
              player: player,
              highlighted: candidate.isNotEmpty,
            ),
          ),
        );
      },
    );
  }
}

class _BenchLabel extends StatelessWidget {
  const _BenchLabel({
    required this.player,
    this.highlighted = false,
    this.lifting = false,
  });

  final PitchPlayer player;
  final bool highlighted;
  final bool lifting;

  @override
  Widget build(BuildContext context) {
    final sentOff = player.sentOff;
    final name = player.name.isEmpty ? "Joueur" : player.name;
    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(minWidth: 72, maxWidth: 120),
        margin: const EdgeInsets.symmetric(vertical: Spacing.xs3),
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.xs,
          vertical: Spacing.xs3,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: highlighted
              ? const Color(0xFF1565C0)
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: sentOff
                ? const Color(0xFFC62828)
                : highlighted
                    ? const Color(0xFF1565C0)
                    : Theme.of(context).dividerColor,
          ),
          boxShadow: lifting
              ? const [
                  BoxShadow(color: Color(0x44000000), blurRadius: 6),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PlayerPhoto(photoUrl: player.photoUrl, size: 22),
            Text(
              shortPitchName(name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 11,
                height: 1.1,
                color: highlighted ? Colors.white : null,
              ),
            ),
            if (player.goals > 0 || player.assists > 0)
              Text(
                "${player.goals} but${player.goals > 1 ? "s" : ""} · ${player.assists} passe${player.assists > 1 ? "s" : ""}",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  height: 1.1,
                  color: highlighted ? Colors.white : null,
                ),
              ),
            if (sentOff)
              Text(
                "Expulsé",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  height: 1.1,
                  color: highlighted ? Colors.white : const Color(0xFFC62828),
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PitchOrientationButton extends StatelessWidget {
  const _PitchOrientationButton({
    required this.sideways,
    required this.onPressed,
  });

  final bool sideways;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xAA000000),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: sideways ? "Terrain vertical" : "Terrain horizontal",
        onPressed: onPressed,
        icon: Icon(
          sideways ? Icons.stay_current_portrait : Icons.stay_current_landscape,
          size: 18,
        ),
        color: Colors.white,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(6),
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      ),
    );
  }
}
