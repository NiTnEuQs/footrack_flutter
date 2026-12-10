import "package:footrack_front/pages/match/domain/pitch_formations.dart";

/// One player moving between the bench (`null`) and a pitch slot.
class PlayerMove {
  const PlayerMove({
    required this.playerId,
    required this.fromSlot,
    required this.toSlot,
  });

  final String playerId;
  final int? fromSlot;
  final int? toSlot;
}

class SubstitutionPlan {
  const SubstitutionPlan({
    required this.playerInId,
    required this.playerOutId,
    required this.slotIndex,
    required this.slots,
  });

  final String playerInId;
  final String playerOutId;
  final int slotIndex;
  final Map<String, int> slots;
}

class PlacementPlan {
  const PlacementPlan({
    required this.slots,
    required this.moves,
  });

  final Map<String, int> slots;
  final List<PlayerMove> moves;
}

sealed class DropPlan {
  const DropPlan();
}

class IgnoredDrop extends DropPlan {
  const IgnoredDrop();
}

class SubstitutionDrop extends DropPlan {
  const SubstitutionDrop(this.substitution);

  final SubstitutionPlan substitution;
}

class PlacementDrop extends DropPlan {
  const PlacementDrop(this.placement);

  final PlacementPlan placement;
}

/// Drops indexes outside the formation and a second player on the same slot.
Map<String, int> normalizeSlots(Map<String, int> slots, int fieldSize) {
  final next = <String, int>{};
  final taken = <int>{};
  slots.forEach((playerId, slot) {
    if (slot < 0 || slot >= fieldSize) return;
    if (taken.add(slot)) next[playerId] = slot;
  });
  return next;
}

String? occupantOf(Map<String, int> slots, int slot) {
  for (final entry in slots.entries) {
    if (entry.value == slot) return entry.key;
  }
  return null;
}

/// Exchanges the current pitch slots of two players. A player who is on the
/// bench stays off the map. Used both to swap two starters and to undo a
/// substitution: the player who came on gives the slot back.
Map<String, int> swapSlots(
  Map<String, int> slots,
  String firstId,
  String secondId,
) {
  if (firstId == secondId) return Map<String, int>.of(slots);
  final next = Map<String, int>.of(slots);
  final firstSlot = next[firstId];
  final secondSlot = next[secondId];
  if (secondSlot == null) {
    next.remove(firstId);
  } else {
    next[firstId] = secondSlot;
  }
  if (firstSlot == null) {
    next.remove(secondId);
  } else {
    next[secondId] = firstSlot;
  }
  return next;
}

Map<String, int> undoSubstitution(
  Map<String, int> slots,
  String playerInId,
  String playerOutId,
) {
  return swapSlots(slots, playerInId, playerOutId);
}

/// Restores [moves] when each player is still where the move left them.
/// A later substitution that moved them away is left untouched.
Map<String, int> undoMoves(Map<String, int> slots, List<PlayerMove> moves) {
  final involved = moves.map((move) => move.playerId).toSet();
  final next = Map<String, int>.of(slots);
  for (final move in moves.reversed) {
    if (next[move.playerId] != move.toSlot) continue;
    final fromSlot = move.fromSlot;
    if (fromSlot == null) {
      next.remove(move.playerId);
      continue;
    }
    final occupant = occupantOf(next, fromSlot);
    if (occupant != null &&
        occupant != move.playerId &&
        !involved.contains(occupant)) {
      continue;
    }
    next[move.playerId] = fromSlot;
  }
  return next;
}

List<PlayerMove> movesForSlotChange(
  Map<String, int> before,
  Map<String, int> after,
) {
  final ids = <String>{...before.keys, ...after.keys};
  final moves = <PlayerMove>[];
  for (final playerId in ids) {
    final fromSlot = before[playerId];
    final toSlot = after[playerId];
    if (fromSlot == toSlot) continue;
    moves.add(
      PlayerMove(playerId: playerId, fromSlot: fromSlot, toSlot: toSlot),
    );
  }
  return moves;
}

/// Bench clock writes for the players who actually moved.
///
/// A player who stays on the bench is absent, so their stamp is left alone.
/// Moving onto the pitch deletes the stamp (`null`). Moving onto the bench
/// starts a new stint at [elapsedSeconds], unless [restoreWhenBenched] has
/// that player: the stored value (null means "since kickoff") is put back.
Map<String, int?> benchSinceWrites({
  required Map<String, String> squadIdByPlayerPath,
  required List<PlayerMove> moves,
  required int elapsedSeconds,
  Map<String, int?> restoreWhenBenched = const {},
}) {
  final writes = <String, int?>{};
  for (final move in moves) {
    final squadId = squadIdByPlayerPath[move.playerId];
    if (squadId == null) continue;
    if (move.toSlot != null) {
      writes[squadId] = null;
      continue;
    }
    if (restoreWhenBenched.containsKey(move.playerId)) {
      writes[squadId] = restoreWhenBenched[move.playerId];
      continue;
    }
    writes[squadId] = elapsedSeconds < 0 ? 0 : elapsedSeconds;
  }
  return writes;
}

/// Desired slot of every squad player. A null value clears the field (bench).
///
/// The whole sheet is written so a follow-up undo still lands if the previous
/// snapshot has not echoed yet.
Map<String, int?> slotWrites({
  required Map<String, String> squadIdByPlayerPath,
  required Map<String, int> nextByPlayerPath,
}) {
  final writes = <String, int?>{};
  squadIdByPlayerPath.forEach((playerPath, squadId) {
    writes[squadId] = nextByPlayerPath[playerPath];
  });
  return writes;
}

DropPlan planDropOnPlayer({
  required Map<String, int> slots,
  required String draggedId,
  required String targetId,
  Set<String> lockedIds = const {},
  Set<int> blockedSlots = const {},
}) {
  if (lockedIds.contains(draggedId) || lockedIds.contains(targetId)) {
    return const IgnoredDrop();
  }
  if (draggedId == targetId) return const IgnoredDrop();
  final draggedSlot = slots[draggedId];
  final targetSlot = slots[targetId];
  if (draggedSlot != null && blockedSlots.contains(draggedSlot)) {
    return const IgnoredDrop();
  }
  if (targetSlot != null && blockedSlots.contains(targetSlot)) {
    return const IgnoredDrop();
  }
  if (draggedSlot == null && targetSlot == null) return const IgnoredDrop();

  if (draggedSlot == null && targetSlot != null) {
    return SubstitutionDrop(
      _substitution(
        slots,
        playerInId: draggedId,
        playerOutId: targetId,
        slotIndex: targetSlot,
      ),
    );
  }

  if (draggedSlot != null && targetSlot == null) {
    return SubstitutionDrop(
      _substitution(
        slots,
        playerInId: targetId,
        playerOutId: draggedId,
        slotIndex: draggedSlot,
      ),
    );
  }

  final fromSlot = draggedSlot;
  final toSlot = targetSlot;
  if (fromSlot == null || toSlot == null) return const IgnoredDrop();
  return PlacementDrop(
    PlacementPlan(
      slots: swapSlots(slots, draggedId, targetId),
      moves: [
        PlayerMove(playerId: draggedId, fromSlot: fromSlot, toSlot: toSlot),
        PlayerMove(playerId: targetId, fromSlot: toSlot, toSlot: fromSlot),
      ],
    ),
  );
}

DropPlan planDropOnSlot({
  required Map<String, int> slots,
  required String draggedId,
  required int slotIndex,
  required int fieldSize,
  Set<String> lockedIds = const {},
  Set<int> blockedSlots = const {},
}) {
  if (lockedIds.contains(draggedId)) return const IgnoredDrop();
  if (slotIndex < 0 || slotIndex >= fieldSize) return const IgnoredDrop();
  if (blockedSlots.contains(slotIndex)) return const IgnoredDrop();
  final fromSlot = slots[draggedId];
  if (fromSlot == slotIndex) return const IgnoredDrop();
  if (fromSlot != null && blockedSlots.contains(fromSlot)) {
    return const IgnoredDrop();
  }
  final occupant = occupantOf(slots, slotIndex);
  if (occupant == null) {
    final next = Map<String, int>.of(slots);
    next[draggedId] = slotIndex;
    return PlacementDrop(
      PlacementPlan(
        slots: next,
        moves: [
          PlayerMove(
            playerId: draggedId,
            fromSlot: fromSlot,
            toSlot: slotIndex,
          ),
        ],
      ),
    );
  }
  return planDropOnPlayer(
    slots: slots,
    draggedId: draggedId,
    targetId: occupant,
    lockedIds: lockedIds,
    blockedSlots: blockedSlots,
  );
}

DropPlan planDropOnBench({
  required Map<String, int> slots,
  required String draggedId,
  Set<String> lockedIds = const {},
}) {
  if (lockedIds.contains(draggedId)) return const IgnoredDrop();
  final fromSlot = slots[draggedId];
  if (fromSlot == null) return const IgnoredDrop();
  final next = Map<String, int>.of(slots)..remove(draggedId);
  return PlacementDrop(
    PlacementPlan(
      slots: next,
      moves: [
        PlayerMove(playerId: draggedId, fromSlot: fromSlot, toSlot: null),
      ],
    ),
  );
}

/// Keeps players whose slot still exists. Extra indexes return to the bench.
Map<String, int> slotsAfterFormat(Map<String, int> slots, PitchFormat format) {
  return normalizeSlots(slots, format.playersOnField);
}

SubstitutionPlan _substitution(
  Map<String, int> slots, {
  required String playerInId,
  required String playerOutId,
  required int slotIndex,
}) {
  final next = Map<String, int>.of(slots)
    ..remove(playerOutId)
    ..[playerInId] = slotIndex;
  return SubstitutionPlan(
    playerInId: playerInId,
    playerOutId: playerOutId,
    slotIndex: slotIndex,
    slots: next,
  );
}
