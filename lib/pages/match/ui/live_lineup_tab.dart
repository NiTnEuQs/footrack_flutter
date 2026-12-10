import "dart:async";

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
import "package:footrack_front/models/opponent_goal.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/models/squad_player.dart";
import "package:footrack_front/models/substitute.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/live_history.dart";
import "package:footrack_front/pages/match/domain/live_lineup.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/domain/pitch_orientation.dart";
import "package:footrack_front/pages/match/ui/pitch_board.dart";
import "package:footrack_front/utils/match_clock.dart";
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
    required this.clock,
    this.compact = false,
    this.onPlayerDragChanged,
    this.onToggleCompact,
    this.onOpponentGoal,
  });

  final Match match;
  final LiveUndoHandle undoHandle;
  final MatchClockController clock;
  final bool compact;
  final ValueChanged<bool>? onPlayerDragChanged;
  final VoidCallback? onToggleCompact;
  final VoidCallback? onOpponentGoal;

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
  final Map<String, int> _benchSinceOverride = {};
  final Set<String> _servingSinBins = {};
  final Set<String> _servedSinBins = {};
  bool _busy = false;
  PitchOrientation? _orientationOverride;
  final ValueNotifier<String?> _dropHint = ValueNotifier(null);
  StreamSubscription<Duration>? _clockTicks;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _clockTicks = widget.clock.elapsed.listen((_) {
      if (!mounted) return;
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkSinBins();
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkSinBins();
    });
  }

  @override
  void dispose() {
    _clockTicks?.cancel();
    _dropHint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final squad = _squad(watch: true);
    final goals = _goals(watch: true);
    final subs = _subs(watch: true);
    final cards = _mergedCards(_cardDocs(watch: true));
    final fouls = _mergedFouls(_foulDocs(watch: true));
    final opponentGoals = _opponentGoals(watch: true);
    final format = _format(watch: true);
    final sheet = _sheetOf(squad, format);
    final marks = slotsOf(sheet.formation);
    final pending = _pendingGoal(goals);
    final cardColors = <String, List<CardColor>>{};
    final sentOff = sentOffPlayerIds(cards);
    final elapsed = _elapsedSeconds();
    final matchStarted = _matchStarted();
    for (final card in cards) {
      cardColors.putIfAbsent(card.playerId, () => []).add(card.color);
    }

    String nameOf(String playerId) => _nameOf(playerId, squad, goals, subs);
    int goalsOf(String playerId) =>
        goals.where((goal) => goal.scorer?.path == playerId).length;
    int assistsOf(String playerId) => goals
        .where((goal) => !goal.passerPending && goal.passer?.path == playerId)
        .length;
    String? sinBinLabelOf(String playerId) {
      if (sentOff.contains(playerId)) return null;
      final card = _activeSinBin(cards, playerId, elapsed);
      if (card == null) return null;
      final startedAt = card.sinBinStartedAtSeconds ?? elapsed;
      return formatSinBinCountdown(
        sinBinRemainingSeconds(
          startedAtSeconds: startedAt,
          elapsedSeconds: elapsed,
        ),
      );
    }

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
        delegate: _isDelegate(squad, playerId),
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
            sinBinLabel: sinBinLabelOf(player.player!.path),
            delegate: _isDelegate(squad, player.player!.path),
            benchMinutes: benchStintMinutes(
              onBench: true,
              sentOff: sentOff.contains(player.player!.path),
              sinBinActive: sinBinLabelOf(player.player!.path) != null,
              matchStarted: matchStarted,
              elapsedSeconds: elapsed,
              benchSinceSeconds:
                  _benchSinceOverride[player.player!.path] ?? player.benchSince,
            ),
          ),
    ]..sort((a, b) {
        if (a.delegate != b.delegate) return a.delegate ? 1 : -1;
        return a.name.compareTo(b.name);
      });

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
      opponentGoals: [
        for (final goal in opponentGoals)
          StoredOpponentGoal(
            id: goal.id,
            minute: goal.getTime(),
            createdAtMillis: goal.createdAt?.millisecondsSinceEpoch ?? 0,
          ),
      ],
      name: nameOf,
    );

    final enabled = !_busy;
    widget.undoHandle.undo =
        !enabled || history.isEmpty ? null : () => _undo(history.first);
    _scheduleCanUndo(enabled && history.isNotEmpty);

    return Column(
      children: [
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
            child: LayoutBuilder(
              builder: (context, constraints) {
                final orientation = _orientationOf();
                return Stack(
                  children: [
                    Positioned.fill(
                      child: PitchBoard(
                        slots: marks,
                        playersBySlot: playersBySlot,
                        orientation: orientation,
                        highlightedPlayerId: pending?.scorer?.path,
                        onTapPlayer: enabled
                            ? (id) => _onTapPlayer(id, pending)
                            : (_) {},
                        onDropOnPlayer: enabled ? _onDropOnPlayer : (_, __) {},
                        onDropOnSlot: enabled ? _onDropOnSlot : (_, __) {},
                        onDragChanged: widget.onPlayerDragChanged,
                        dropHint: _dropHint,
                        blockedSlots: blockedSlotIndexes(cards),
                      ),
                    ),
                    Positioned(
                      top: 2,
                      left: 2,
                      child: _PitchOverlayButton(
                        tooltip: "Formation",
                        onPressed: enabled
                            ? () =>
                                _pickFormation(sheet.format, sheet.formation)
                            : null,
                        child: Text(
                          sheet.formation.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: _PitchOverlayButton(
                        tooltip: "Tourner le terrain",
                        onPressed: _cycleOrientation,
                        child: const Icon(
                          Icons.screen_rotation,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    _opponentGoalButton(
                      constraints: constraints,
                      marks: marks,
                      enabled: enabled && widget.onOpponentGoal != null,
                    ),
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: _PitchOverlayButton(
                        tooltip: "Plein écran",
                        onPressed: widget.onToggleCompact,
                        child: Icon(
                          widget.compact
                              ? Icons.fullscreen_exit
                              : Icons.fullscreen,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                );
              },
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
          dropHint: _dropHint,
        ),
      ],
    );
  }

  PitchOrientation _orientationOf() {
    final stored = pitchOrientationFromStorage(widget.match.pitchOrientation);
    final override = _orientationOverride;
    if (override == null || override == stored) return stored;
    return override;
  }

  void _cycleOrientation() {
    final previous = _orientationOf();
    final next = nextPitchOrientation(previous);
    setState(() => _orientationOverride = next);
    _send(
      LiveChange(pitchOrientation: next.name),
    ).then((result) {
      if (!mounted || result != null) return;
      setState(() => _orientationOverride = previous);
      _toast("Impossible d'enregistrer la vue");
    }, onError: (_) {
      if (!mounted) return;
      setState(() => _orientationOverride = previous);
      _toast("Impossible d'enregistrer la vue");
    });
  }

  Widget _opponentGoalButton({
    required BoxConstraints constraints,
    required List<PitchSlot> marks,
    required bool enabled,
  }) {
    if (!marks.any((slot) => slot.goalkeeper)) return const SizedBox.shrink();
    final box = opponentGoalButtonBox(
      pitchWidth: constraints.maxWidth,
      pitchHeight: constraints.maxHeight,
    );
    return Positioned(
      left: box.left,
      top: box.top,
      width: box.width,
      height: box.height,
      child: Material(
        color: enabled
            ? const Color(0xFFC62828)
            : const Color(0xFFC62828).withAlpha(90),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: enabled ? widget.onOpponentGoal : null,
          borderRadius: BorderRadius.circular(8),
          child: const Center(
            child: Text(
              "But adverse",
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ),
        ),
      ),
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

  bool _isDelegate(List<SquadPlayer> squad, String playerId) {
    for (final squadPlayer in squad) {
      if (squadPlayer.player?.path != playerId) continue;
      return squadPlayer.getPlayer(ref).getRole() == PlayerRoleEnum.delegate;
    }
    return false;
  }

  bool _isFieldPlayer(SquadPlayer squadPlayer, {required bool watch}) {
    final player = watch
        ? squadPlayer.getPlayer(ref)
        : ref.read(squadPlayer.playerProvider);
    final role = player.getRole();
    return role == PlayerRoleEnum.player || role == PlayerRoleEnum.delegate;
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

  Map<String, int> _benchOverrideBackup = {};

  int? _benchStamp(String playerPath) {
    if (_benchSinceOverride.containsKey(playerPath)) {
      return _benchSinceOverride[playerPath];
    }
    for (final player in _squad(watch: false)) {
      if (player.player?.path == playerPath) return player.benchSince;
    }
    return null;
  }

  Map<String, int?> _benchWrites(
    _LineupSheet sheet,
    Map<String, int> before,
    Map<String, int> after, {
    Map<String, int?> restoreWhenBenched = const {},
  }) {
    return benchSinceWrites(
      squadIdByPlayerPath: sheet.squadIdByPlayerPath,
      moves: movesForSlotChange(before, after),
      elapsedSeconds: _elapsedSeconds(),
      restoreWhenBenched: restoreWhenBenched,
    );
  }

  void _previewSlots(
    Map<String, int> before,
    Map<String, int> after, {
    Map<String, int?> restoreWhenBenched = const {},
  }) {
    _benchOverrideBackup = Map<String, int>.of(_benchSinceOverride);
    final arrivals = <String, int?>{};
    for (final move in movesForSlotChange(before, after)) {
      if (move.toSlot != null) continue;
      if (restoreWhenBenched.containsKey(move.playerId)) {
        arrivals[move.playerId] = restoreWhenBenched[move.playerId];
      } else {
        arrivals[move.playerId] = _elapsedSeconds();
      }
    }
    _showSlots(after, arrivals: arrivals);
  }

  void _revertPreview(Map<String, int> before) {
    if (!mounted) return;
    setState(() {
      _optimisticSlots = Map<String, int>.of(before);
      _benchSinceOverride
        ..clear()
        ..addAll(_benchOverrideBackup);
    });
  }

  void _showSlots(
    Map<String, int> slots, {
    Map<String, int?> arrivals = const {},
  }) {
    if (!mounted) return;
    setState(() {
      _optimisticSlots = Map<String, int>.of(slots);
      arrivals.forEach((id, since) {
        if (since == null) {
          _benchSinceOverride.remove(id);
        } else {
          _benchSinceOverride[id] = since;
        }
      });
      for (final id in slots.keys) {
        _benchSinceOverride.remove(id);
      }
    });
  }

  bool _matchStarted() => widget.match.getStatus() != MatchStatusEnum.none;

  int _elapsedSeconds() {
    final status = widget.match.getStatus();
    if (status.runsClock && widget.clock.isRunning) {
      return widget.clock.current.inSeconds;
    }
    return widget.match.getTime() ?? 0;
  }

  List<OpponentGoal> _opponentGoals({required bool watch}) {
    final goals = watch
        ? widget.match.getOpponentGoals(ref)
        : ref.read(widget.match.opponentGoalsProvider);
    return goals;
  }

  StoredCard? _activeSinBin(
    List<StoredCard> cards,
    String playerId,
    int elapsed,
  ) {
    for (final card in cards) {
      if (card.playerId != playerId ||
          !card.sinBin ||
          card.sinBinServed ||
          _servedSinBins.contains(card.id)) {
        continue;
      }
      final startedAt = card.sinBinStartedAtSeconds;
      if (startedAt == null) return card;
      if (sinBinRemainingSeconds(
            startedAtSeconds: startedAt,
            elapsedSeconds: elapsed,
          ) >
          0) {
        return card;
      }
    }
    return null;
  }

  void _checkSinBins() {
    if (_busy) return;
    final cards = _mergedCards(_cardDocs(watch: false));
    final sentOff = sentOffPlayerIds(cards);
    final elapsed = _elapsedSeconds();
    for (final card in cards) {
      if (!card.sinBin ||
          card.sinBinServed ||
          _servedSinBins.contains(card.id) ||
          sentOff.contains(card.playerId)) {
        continue;
      }
      if (_servingSinBins.contains(card.id)) continue;
      final startedAt = card.sinBinStartedAtSeconds;
      if (startedAt == null) continue;
      if (sinBinRemainingSeconds(
            startedAtSeconds: startedAt,
            elapsedSeconds: elapsed,
          ) >
          0) {
        continue;
      }
      _servingSinBins.add(card.id);
      _finishSinBin(card, startedAt + sinBinLengthSeconds);
    }
  }

  Future<void> _finishSinBin(StoredCard card, int benchFrom) async {
    final squad = _squad(watch: false);
    final sheet = _sheetOf(squad, _format(watch: false));
    final next = lineupAfterCardUndo(
      slots: sheet.slots,
      playerId: card.playerId,
      sentOff: false,
      sinBin: true,
      slotBefore: card.slotBefore,
    );
    final returned = next[card.playerId] != null;
    final squadId = sheet.squadIdByPlayerPath[card.playerId];
    if (returned) _previewSlots(sheet.slots, next);
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: returned ? _writes(sheet, next) : const {},
          benchSince:
              returned ? _benchWrites(sheet, sheet.slots, next) : const {},
          patchCardId: card.id,
          patchSinBinServed: true,
          benchSinceOnly:
              !returned && squadId != null ? {squadId: benchFrom} : const {},
        ),
      ),
    );
    _servingSinBins.remove(card.id);
    if (saved == null) {
      if (returned) _revertPreview(sheet.slots);
      return;
    }
    _servedSinBins.add(card.id);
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
          sinBin: card.sinBin,
          sinBinStartedAtSeconds: card.sinBinStartedAtSeconds,
          sinBinServed: card.sinBinServed,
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
    final cards = _mergedCards(_cardDocs(watch: false));
    final elapsed = _elapsedSeconds();
    final sinBinned = <String>{};
    for (final card in cards) {
      if (_activeSinBin(cards, card.playerId, elapsed) != null) {
        sinBinned.add(card.playerId);
      }
    }
    return {
      ...sentOffPlayerIds(cards),
      ..._pendingSentOff,
      ...sinBinned,
    };
  }

  Set<int> _blockedSlots() {
    return blockedSlotIndexes(_mergedCards(_cardDocs(watch: false)));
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
    final goals = _goals(watch: false);
    final fouls = _mergedFouls(_foulDocs(watch: false));
    final cards = _mergedCards(_cardDocs(watch: false));
    final cardColors = colorsOf(cards, playerId);
    final counted = countCards(cardColors);
    final action = await showPlayerActions(
      context,
      name: _nameOf(playerId, squad, goals, _subs(watch: false)),
      photoUrl: _photoOf(playerId, squad),
      format: _format(watch: false),
      allowRemove: bench,
      allowGoal: !bench,
      allowFoul: !bench,
      goals: goals.where((goal) => goal.scorer?.path == playerId).length,
      assists: goals
          .where((goal) => !goal.passerPending && goal.passer?.path == playerId)
          .length,
      fouls: fouls.where((foul) => foul.playerId == playerId).length,
      blueCards: counted.blue,
      yellowCards: counted.yellow,
      redCards: counted.red,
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
      builder: (_) => const AlertSquadPlayer(keepOpen: true),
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
        blockedSlots: _blockedSlots(),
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
        blockedSlots: _blockedSlots(),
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

  Future<void> _pickFormation(
    PitchFormat format,
    FormationSpec current,
  ) async {
    final chosen = await showDialog<FormationSpec>(
      context: context,
      builder: (context) {
        return SimpleDialog(
          title: const Text("Formation"),
          children: [
            for (final item in formationsFor(format))
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, item),
                child: Text(
                  item.id,
                  style: TextStyle(
                    fontWeight: item.id == current.id
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ),
          ],
        );
      },
    );
    if (chosen == null) return;
    await _onFormation(chosen);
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
      format: _format(watch: false),
      slots: sheet.slots,
      playerId: playerId,
      color: color,
      existingColors: existing,
    );
    if (decision.leavesPitch) {
      _previewSlots(sheet.slots, decision.slots);
      if (decision.sentOff) setState(() => _pendingSentOff.add(playerId));
    }
    final minute = _minute();
    final elapsed = _elapsedSeconds();
    final saved = await _run(
      () => _send(
        LiveChange(
          slots:
              decision.leavesPitch ? _writes(sheet, decision.slots) : const {},
          benchSince: decision.leavesPitch
              ? _benchWrites(sheet, sheet.slots, decision.slots)
              : const {},
          createCard: true,
          cardPlayerPath: playerId,
          cardColor: color.storageValue,
          cardMinute: minute,
          cardSentOff: decision.sentOff,
          cardSinBin: decision.sinBin,
          cardSinBinStartedAtSeconds: decision.sinBin ? elapsed : null,
          cardSlotBefore: decision.slotBefore,
        ),
      ),
    );
    if (saved == null) {
      if (decision.leavesPitch) {
        _revertPreview(sheet.slots);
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
          sinBin: decision.sinBin,
          sinBinStartedAtSeconds: decision.sinBin ? elapsed : null,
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
    final incomingBench = _benchStamp(plan.playerInId);
    _previewSlots(sheet.slots, plan.slots);
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: _writes(sheet, plan.slots),
          benchSince: _benchWrites(sheet, sheet.slots, plan.slots),
          createSubstitute: true,
          playerInPath: plan.playerInId,
          playerOutPath: plan.playerOutId,
          substituteMinute: _minute(),
          playerInBenchSinceKnown: true,
          playerInBenchSince: incomingBench,
        ),
      ),
    );
    if (saved == null) _revertPreview(sheet.slots);
  }

  Future<void> _commitPlacement(PlacementPlan plan) async {
    final sheet = _sheetOf(_squad(watch: false), _format(watch: false));
    final benchBefore = <String, int?>{
      for (final move in plan.moves)
        if (move.fromSlot == null) move.playerId: _benchStamp(move.playerId),
    };
    _previewSlots(sheet.slots, plan.slots);
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: _writes(sheet, plan.slots),
          benchSince: _benchWrites(sheet, sheet.slots, plan.slots),
        ),
      ),
    );
    if (saved == null) {
      _revertPreview(sheet.slots);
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
          benchSinceBefore: benchBefore,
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
        final sub = _subById(substituteId);
        final restore = <String, int?>{};
        if (sub != null && sub.playerInBenchSinceKnown) {
          restore[playerInId] = sub.playerInBenchSince;
        }
        _previewSlots(sheet.slots, next, restoreWhenBenched: restore);
        final saved = await _run(
          () => _send(
            LiveChange(
              slots: _writes(sheet, next),
              benchSince: _benchWrites(
                sheet,
                sheet.slots,
                next,
                restoreWhenBenched: restore,
              ),
              deleteSubstituteId: substituteId,
            ),
          ),
        );
        if (saved == null) _revertPreview(sheet.slots);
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
      case HistoryKind.opponentGoal:
        final goalId = row.opponentGoalId;
        if (goalId == null) return;
        await _undoOpponentGoal(goalId);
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
      sinBin: card.sinBin && !card.sinBinServed,
      slotBefore: card.slotBefore,
    );
    final restore = card.sentOff || (card.sinBin && !card.sinBinServed);
    if (restore) _previewSlots(sheet.slots, next);
    setState(() => _hiddenCards.add(cardId));
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: restore ? _writes(sheet, next) : const {},
          benchSince:
              restore ? _benchWrites(sheet, sheet.slots, next) : const {},
          deleteCardId: cardId,
        ),
      ),
    );
    if (saved != null) return;
    if (!mounted) return;
    setState(() => _hiddenCards.remove(cardId));
    if (restore) _revertPreview(sheet.slots);
  }

  Substitute? _subById(String id) {
    for (final sub in _subs(watch: false)) {
      if (sub.id == id) return sub;
    }
    return null;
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

  Future<void> _undoOpponentGoal(String goalId) async {
    final current = widget.match.getScoreOpponent();
    final next = current > 0 ? current - 1 : 0;
    await _run(
      () => _send(
        LiveChange(
          deleteOpponentGoalId: goalId,
          opponentScore: next,
        ),
      ),
    );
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
    _previewSlots(
      sheet.slots,
      next,
      restoreWhenBenched: placement.benchSinceBefore,
    );
    final saved = await _run(
      () => _send(
        LiveChange(
          slots: _writes(sheet, next),
          benchSince: _benchWrites(
            sheet,
            sheet.slots,
            next,
            restoreWhenBenched: placement.benchSinceBefore,
          ),
        ),
      ),
    );
    if (saved == null || !mounted) {
      if (saved == null) _revertPreview(sheet.slots);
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
    required this.dropHint,
  });

  final List<PitchPlayer> players;
  final bool enabled;
  final ValueChanged<String> onDropOnBench;
  final void Function(String draggedId, String targetId) onDropOnPlayer;
  final ValueChanged<String>? onTapPlayer;
  final VoidCallback? onAddPlayer;
  final ValueChanged<bool>? onDragChanged;
  final ValueNotifier<String?> dropHint;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: Row(
        children: [
          DragTarget<String>(
            onWillAcceptWithDetails: (_) => enabled,
            onMove: (_) => dropHint.value = "Banc",
            onLeave: (_) {
              if (dropHint.value == "Banc") dropHint.value = null;
            },
            onAcceptWithDetails: (details) => onDropOnBench(details.data),
            builder: (context, candidate, rejected) {
              final hot = candidate.isNotEmpty;
              return Material(
                color: hot
                    ? Theme.of(context).colorScheme.primaryContainer
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: onAddPlayer,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 56,
                    margin: const EdgeInsets.only(left: Spacing.xs),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: hot
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).dividerColor,
                      ),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.person_add, size: 18),
                        SizedBox(height: 2),
                        Text(
                          "Banc",
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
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
                        enabled: enabled &&
                            !player.sentOff &&
                            player.sinBinLabel == null,
                        onTap: onTapPlayer == null
                            ? null
                            : () => onTapPlayer!(player.id),
                        onDragChanged: onDragChanged,
                        dropHint: dropHint,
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
    required this.dropHint,
  });

  final PitchPlayer player;
  final bool enabled;
  final ValueChanged<String> onDrop;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onDragChanged;
  final ValueNotifier<String?> dropHint;

  @override
  Widget build(BuildContext context) {
    final label = substitutionHint(player.name);
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          enabled && details.data != player.id,
      onMove: (_) => dropHint.value = label,
      onLeave: (_) {
        if (dropHint.value == label) dropHint.value = null;
      },
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidate, rejected) {
        return LongPressDraggable<String>(
          data: player.id,
          maxSimultaneousDrags: enabled ? 1 : 0,
          dragAnchorStrategy: feedbackAboveFinger,
          hapticFeedbackOnStart: true,
          onDragStarted: () => onDragChanged?.call(true),
          onDragEnd: (_) {
            dropHint.value = null;
            onDragChanged?.call(false);
          },
          feedback: ValueListenableBuilder<String?>(
            valueListenable: dropHint,
            builder: (context, hint, _) {
              return _BenchLabel(player: player, lifting: true, hint: hint);
            },
          ),
          childWhenDragging: Opacity(
            opacity: 0.3,
            child: _BenchLabel(player: player),
          ),
          child: GestureDetector(
            onTap: onTap,
            child: _BenchLabel(player: player),
          ),
        );
      },
    );
  }
}

class _BenchLabel extends StatelessWidget {
  const _BenchLabel({
    required this.player,
    this.lifting = false,
    this.hint,
  });

  final PitchPlayer player;
  final bool lifting;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final sentOff = player.sentOff;
    final name = player.name.isEmpty ? "Joueur" : player.name;
    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(minWidth: 72, maxWidth: 140),
        margin: const EdgeInsets.symmetric(vertical: Spacing.xs3),
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.xs,
          vertical: Spacing.xs3,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: sentOff
                ? const Color(0xFFC62828)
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
            if (player.delegate)
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  "Délégué",
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 9,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            if (hint != null)
              Text(
                hint!,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                ),
              ),
            Text(
              shortPitchName(name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 11,
                height: 1.1,
              ),
            ),
            if (player.goals > 0 || player.assists > 0)
              Text(
                "${player.goals} but${player.goals > 1 ? "s" : ""} · ${player.assists} passe${player.assists > 1 ? "s" : ""}",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  height: 1.1,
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
                  color: const Color(0xFFC62828),
                  fontWeight: FontWeight.w700,
                ),
              )
            else if (player.sinBinLabel != null)
              Text(
                player.sinBinLabel!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.1,
                  color: const Color(0xFFF9A825),
                  fontWeight: FontWeight.w700,
                ),
              )
            else if (player.benchMinutes != null)
              Text(
                "${player.benchMinutes}' sur le banc",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  height: 1.1,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PitchOverlayButton extends StatelessWidget {
  const _PitchOverlayButton({
    required this.tooltip,
    required this.onPressed,
    required this.child,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xAA000000),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Tooltip(
          message: tooltip,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
