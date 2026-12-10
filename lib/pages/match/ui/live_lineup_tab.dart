import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/database/live_change.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/enums/player_roles_enum.dart";
import "package:footrack_front/models/extensions/goal_extension.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/extensions/squad_player_extension.dart";
import "package:footrack_front/models/extensions/substitute_extension.dart";
import "package:footrack_front/models/goal.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/models/squad_player.dart";
import "package:footrack_front/models/substitute.dart";
import "package:footrack_front/pages/match/domain/live_history.dart";
import "package:footrack_front/pages/match/domain/live_lineup.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/ui/pitch_board.dart";
import "package:footrack_front/pages/squad/ui/squad_screen.dart";

class LiveLineupTab extends ConsumerStatefulWidget {
  const LiveLineupTab({
    super.key,
    required this.match,
  });

  final Match match;

  @override
  ConsumerState<LiveLineupTab> createState() => _LiveLineupTabState();
}

class _LiveLineupTabState extends ConsumerState<LiveLineupTab>
    with AutomaticKeepAliveClientMixin {
  final List<StoredPlacement> _placements = [];
  Map<String, int>? _optimisticSlots;
  PitchFormat? _optimisticFormat;
  String? _optimisticFormation;
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final squad = _squad(watch: true);
    final goals = _goals(watch: true);
    final subs = _subs(watch: true);
    final sheet = _sheetOf(squad);
    final marks = slotsOf(sheet.formation);
    final pending = _pendingGoal(goals);

    String nameOf(String playerId) => _nameOf(playerId, squad, goals, subs);

    final playersBySlot = <int, PitchPlayer>{};
    sheet.slots.forEach((playerId, slot) {
      playersBySlot[slot] = PitchPlayer(
        id: playerId,
        name: nameOf(playerId),
        goalkeeper: slot == 0,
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
      name: nameOf,
    );

    final enabled = !_busy;

    return Column(
      children: [
        _TacticsBar(
          format: sheet.format,
          formation: sheet.formation,
          enabled: enabled,
          onFormat: _onFormat,
          onFormation: _onFormation,
        ),
        if (pending != null)
          _PasserBar(
            scorer: nameOf(pending.scorer?.path ?? ""),
            enabled: enabled,
            onNoPasser: () => _assignPasser(pending, null),
          ),
        Expanded(
          flex: 5,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.xs,
              Spacing.xs2,
              Spacing.xs,
              Spacing.xs2,
            ),
            child: PitchBoard(
              slots: marks,
              playersBySlot: playersBySlot,
              highlightedPlayerId: pending?.scorer?.path,
              onTapPlayer: enabled ? (id) => _onTapPlayer(id, pending) : (_) {},
              onDropOnPlayer: enabled ? _onDropOnPlayer : (_, __) {},
              onDropOnSlot: enabled ? _onDropOnSlot : (_, __) {},
            ),
          ),
        ),
        _BenchBar(
          players: bench,
          enabled: enabled,
          onDropOnBench: _onDropOnBench,
          onDropOnPlayer: _onDropOnPlayer,
          onAddPlayers: squad.isEmpty ? _openSquad : null,
        ),
        _HistoryPanel(
          rows: history,
          enabled: enabled,
          onUndo: _undo,
          onUndoLatest: history.isEmpty ? null : () => _undo(history.first),
        ),
      ],
    );
  }

  List<SquadPlayer> _squad({required bool watch}) {
    final squad = watch
        ? widget.match.getSquad(ref)
        : ref.read(widget.match.squadProvider);
    return squad.where((player) => _isFieldPlayer(player, watch: watch)).toList();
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

  bool _isFieldPlayer(SquadPlayer squadPlayer, {required bool watch}) {
    final player = watch
        ? squadPlayer.getPlayer(ref)
        : ref.read(squadPlayer.playerProvider);
    return player.getRole() == PlayerRoleEnum.player;
  }

  _LineupSheet _sheetOf(List<SquadPlayer> squad) {
    final format = _optimisticFormat ?? widget.match.getPitchFormat();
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
    final stored = normalizeSlots(raw, widget.match.getFormation().playersOnField);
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
    final formatSynced = _optimisticFormat == null ||
        _optimisticFormat == widget.match.getPitchFormat();
    final formationSynced = _optimisticFormation == null ||
        _optimisticFormation == widget.match.formation;
    if (_sameSlots(stored, optimistic) && formatSynced && formationSynced) {
      _optimisticSlots = null;
      _optimisticFormat = null;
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

  void _showTactics({
    required Map<String, int> slots,
    required PitchFormat format,
    required String formationId,
  }) {
    if (!mounted) return;
    setState(() {
      _optimisticSlots = Map<String, int>.of(slots);
      _optimisticFormat = format;
      _optimisticFormation = formationId;
    });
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
      final scorerName = _named(goal.scorer?.path, playerId, goal.getScorer(ref));
      if (scorerName != null) return scorerName;
      final passerName = _named(goal.passer?.path, playerId, goal.getPasser(ref));
      if (passerName != null) return passerName;
    }
    for (final sub in subs) {
      final incoming = _named(sub.playerIn?.path, playerId, sub.getPlayerIn(ref));
      if (incoming != null) return incoming;
      final outgoing = _named(sub.playerOut?.path, playerId, sub.getPlayerOut(ref));
      if (outgoing != null) return outgoing;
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

  Future<void> _onTapPlayer(String playerId, Goal? pending) async {
    if (pending != null) {
      if (pending.scorer?.path == playerId) return;
      await _assignPasser(pending, playerId);
      return;
    }
    await _score(playerId);
  }

  Future<void> _onDropOnPlayer(String draggedId, String targetId) async {
    final sheet = _sheetOf(_squad(watch: false));
    await _apply(
      planDropOnPlayer(
        slots: sheet.slots,
        draggedId: draggedId,
        targetId: targetId,
      ),
    );
  }

  Future<void> _onDropOnSlot(String draggedId, int slotIndex) async {
    final sheet = _sheetOf(_squad(watch: false));
    await _apply(
      planDropOnSlot(
        slots: sheet.slots,
        draggedId: draggedId,
        slotIndex: slotIndex,
        fieldSize: sheet.formation.playersOnField,
      ),
    );
  }

  Future<void> _onDropOnBench(String draggedId) async {
    final sheet = _sheetOf(_squad(watch: false));
    await _apply(planDropOnBench(slots: sheet.slots, draggedId: draggedId));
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

  Future<void> _onFormat(PitchFormat format) async {
    final sheet = _sheetOf(_squad(watch: false));
    if (format == sheet.format) return;
    final formation = formationsFor(format).first;
    final after = slotsAfterFormat(sheet.slots, format);
    final moves = movesForSlotChange(sheet.slots, after);
    await _commitPlacement(
      PlacementPlan(slots: after, moves: moves),
      pitchFormat: format.storageValue,
      formationId: formation.id,
      formatBefore: moves.isEmpty ? null : sheet.format.storageValue,
      formationBefore: moves.isEmpty ? null : sheet.formation.id,
      recordHistory: moves.isNotEmpty,
    );
  }

  Future<void> _onFormation(FormationSpec formation) async {
    final sheet = _sheetOf(_squad(watch: false));
    if (formation.id == sheet.formation.id) return;
    _showTactics(
      slots: sheet.slots,
      format: sheet.format,
      formationId: formation.id,
    );
    final saved = await _run(
      () => _send(LiveChange(formation: formation.id)),
    );
    if (!saved) {
      _showTactics(
        slots: sheet.slots,
        format: sheet.format,
        formationId: sheet.formation.id,
      );
    }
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

  Future<void> _commitSubstitution(SubstitutionPlan plan) async {
    final sheet = _sheetOf(_squad(watch: false));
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
    if (!saved) _showSlots(sheet.slots);
  }

  Future<void> _commitPlacement(
    PlacementPlan plan, {
    String? pitchFormat,
    String? formationId,
    String? formatBefore,
    String? formationBefore,
    bool recordHistory = true,
  }) async {
    final sheet = _sheetOf(_squad(watch: false));
    final changesTactics = pitchFormat != null || formationId != null;
    if (changesTactics) {
      _showTactics(
        slots: plan.slots,
        format: pitchFormat == null
            ? sheet.format
            : pitchFormatFromStorage(pitchFormat),
        formationId: formationId ?? sheet.formation.id,
      );
    } else {
      _showSlots(plan.slots);
    }
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: _writes(sheet, plan.slots),
          pitchFormat: pitchFormat,
          formation: formationId,
        ),
      ),
    );
    if (!saved) {
      if (changesTactics) {
        _showTactics(
          slots: sheet.slots,
          format: sheet.format,
          formationId: sheet.formation.id,
        );
      } else {
        _showSlots(sheet.slots);
      }
      return;
    }
    if (!recordHistory || plan.moves.isEmpty || !mounted) return;
    setState(() {
      _placements.add(
        StoredPlacement(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          moves: plan.moves,
          sortMillis: DateTime.now().millisecondsSinceEpoch,
          minute: _minute(),
          formatBefore: formatBefore,
          formationBefore: formationBefore,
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
        final sheet = _sheetOf(_squad(watch: false));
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
        if (!saved) _showSlots(sheet.slots);
      case HistoryKind.placement:
        final placementId = row.placementId;
        if (placementId == null) return;
        await _undoPlacement(placementId);
    }
  }

  Future<void> _undoPlacement(String placementId) async {
    final placement = _placements.where((item) => item.id == placementId).firstOrNull;
    if (placement == null) return;
    final sheet = _sheetOf(_squad(watch: false));
    final next = undoMoves(sheet.slots, placement.moves);
    final changesTactics =
        placement.formatBefore != null || placement.formationBefore != null;
    if (changesTactics) {
      _showTactics(
        slots: next,
        format: pitchFormatFromStorage(
          placement.formatBefore ?? sheet.format.storageValue,
        ),
        formationId: placement.formationBefore ?? sheet.formation.id,
      );
    } else {
      _showSlots(next);
    }
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: _writes(sheet, next),
          pitchFormat: placement.formatBefore,
          formation: placement.formationBefore,
        ),
      ),
    );
    if (!saved || !mounted) {
      if (!saved) {
        _showTactics(
          slots: sheet.slots,
          format: sheet.format,
          formationId: sheet.formation.id,
        );
      }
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

  /// Returns whether the write was accepted. Shows a snackbar on failure.
  Future<bool> _run(Future<LiveChangeResult?> Function() send) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      final result = await send();
      if (!mounted) return false;
      if (result == null) {
        _toast("Impossible d'enregistrer l'action");
        return false;
      }
      return true;
    } catch (_) {
      if (mounted) _toast("Impossible d'enregistrer l'action");
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _openSquad() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const SquadScreen(),
      ),
    );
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
    required this.onFormat,
    required this.onFormation,
  });

  final PitchFormat format;
  final FormationSpec formation;
  final bool enabled;
  final ValueChanged<PitchFormat> onFormat;
  final ValueChanged<FormationSpec> onFormation;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.xs, Spacing.xs2, Spacing.xs, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final value in PitchFormat.values)
                Padding(
                  padding: const EdgeInsets.only(right: Spacing.xs),
                  child: ChoiceChip(
                    label: Text(value.label),
                    selected: value == format,
                    onSelected: !enabled
                        ? null
                        : (selected) {
                            if (selected) onFormat(value);
                          },
                  ),
                ),
            ],
          ),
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
    required this.onAddPlayers,
  });

  final List<PitchPlayer> players;
  final bool enabled;
  final ValueChanged<String> onDropOnBench;
  final void Function(String draggedId, String targetId) onDropOnPlayer;
  final VoidCallback? onAddPlayers;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: Row(
        children: [
          DragTarget<String>(
            onWillAcceptWithDetails: (_) => enabled,
            onAcceptWithDetails: (details) => onDropOnBench(details.data),
            builder: (context, candidate, rejected) {
              final hot = candidate.isNotEmpty;
              return Container(
                width: 72,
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
          Expanded(
            child: players.isEmpty
                ? Center(
                    child: onAddPlayers == null
                        ? Text(
                            "Banc vide",
                            style: Theme.of(context).textTheme.bodyMedium,
                          )
                        : TextButton(
                            onPressed: onAddPlayers,
                            child: const Text("Ajouter des joueurs"),
                          ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
                    itemCount: players.length,
                    separatorBuilder: (_, __) => const SizedBox(width: Spacing.xs),
                    itemBuilder: (context, index) {
                      final player = players[index];
                      return _BenchChip(
                        player: player,
                        enabled: enabled,
                        onDrop: (draggedId) => onDropOnPlayer(draggedId, player.id),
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
  });

  final PitchPlayer player;
  final bool enabled;
  final ValueChanged<String> onDrop;

  @override
  Widget build(BuildContext context) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => enabled && details.data != player.id,
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidate, rejected) {
        return LongPressDraggable<String>(
          data: player.id,
          delay: const Duration(milliseconds: 120),
          hapticFeedbackOnStart: true,
          maxSimultaneousDrags: enabled ? 1 : 0,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          feedback: _BenchLabel(name: player.name, lifting: true),
          childWhenDragging: Opacity(
            opacity: 0.3,
            child: _BenchLabel(name: player.name),
          ),
          child: _BenchLabel(
            name: player.name,
            highlighted: candidate.isNotEmpty,
          ),
        );
      },
    );
  }
}

class _BenchLabel extends StatelessWidget {
  const _BenchLabel({
    required this.name,
    this.highlighted = false,
    this.lifting = false,
  });

  final String name;
  final bool highlighted;
  final bool lifting;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(minWidth: 72, maxWidth: 120),
        margin: const EdgeInsets.symmetric(vertical: Spacing.xs),
        padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: highlighted
              ? const Color(0xFF1565C0)
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: highlighted ? const Color(0xFF1565C0) : Theme.of(context).dividerColor,
          ),
          boxShadow: lifting
              ? const [
                  BoxShadow(color: Color(0x44000000), blurRadius: 6),
                ]
              : null,
        ),
        child: Text(
          shortPitchName(name.isEmpty ? "Joueur" : name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: highlighted ? Colors.white : null,
          ),
        ),
      ),
    );
  }
}

class _HistoryPanel extends StatelessWidget {
  const _HistoryPanel({
    required this.rows,
    required this.enabled,
    required this.onUndo,
    required this.onUndoLatest,
  });

  final List<HistoryRow> rows;
  final bool enabled;
  final ValueChanged<HistoryRow> onUndo;
  final VoidCallback? onUndoLatest;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.xs2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    "Historique",
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: enabled ? onUndoLatest : null,
                  icon: const Icon(Icons.undo),
                  label: const Text("Annuler"),
                ),
              ],
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? Center(
                    child: Text(
                      "Aucune action",
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => Container(
                      height: 1,
                      color: Colors.black.withAlpha(10),
                    ),
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      return ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        title: Text(row.title),
                        subtitle: row.subtitle.isEmpty ? null : Text(row.subtitle),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (row.minute != null)
                              Text(
                                "${row.minute}'",
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            IconButton(
                              tooltip: "Annuler",
                              onPressed: enabled ? () => onUndo(row) : null,
                              icon: const Icon(Icons.undo),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
