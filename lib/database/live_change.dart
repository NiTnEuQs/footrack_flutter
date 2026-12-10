/// One atomic write from the live lineup tab.
///
/// Slot values are squad-document ids. A null slot removes the field so the
/// player returns to the bench.
class LiveChange {
  const LiveChange({
    this.formation,
    this.pitchOrientation,
    this.compactPitch,
    this.slots = const {},
    this.createGoal = false,
    this.scorerPath,
    this.goalMinute,
    this.patchGoalId,
    this.patchPasserPending,
    this.patchPasserPath,
    this.clearPasser = false,
    this.deleteGoalId,
    this.createSubstitute = false,
    this.playerInPath,
    this.playerOutPath,
    this.substituteMinute,
    this.playerInBenchSince,
    this.playerInBenchSinceKnown = false,
    this.deleteSubstituteId,
    this.createCard = false,
    this.cardPlayerPath,
    this.cardColor,
    this.cardMinute,
    this.cardSentOff = false,
    this.cardSinBin = false,
    this.cardSinBinStartedAtSeconds,
    this.cardSlotBefore,
    this.deleteCardId,
    this.patchCardId,
    this.patchCardMinute,
    this.patchCardMinuteSet = false,
    this.patchCardPlayerPath,
    this.patchSinBinServed = false,
    this.createFoul = false,
    this.foulPlayerPath,
    this.foulMinute,
    this.deleteFoulId,
    this.patchFoulId,
    this.patchFoulMinute,
    this.patchFoulPlayerPath,
    this.createOpponentGoal = false,
    this.opponentGoalMinute,
    this.deleteOpponentGoalId,
    this.patchOpponentGoalId,
    this.patchOpponentGoalMinute,
    this.opponentScore,
    this.benchSinceSeconds,
    this.benchSince = const {},
    this.benchSinceOnly = const {},
  });

  final String? formation;

  /// [PitchOrientation.name] saved on the match, the same way as [formation].
  final String? pitchOrientation;

  /// Fullscreen pitch. Null leaves the stored value alone.
  final bool? compactPitch;

  final Map<String, int?> slots;

  final bool createGoal;
  final String? scorerPath;
  final int? goalMinute;

  final String? patchGoalId;
  final bool? patchPasserPending;
  final String? patchPasserPath;
  final bool clearPasser;

  final String? deleteGoalId;

  final bool createSubstitute;
  final String? playerInPath;
  final String? playerOutPath;
  final int? substituteMinute;

  /// Bench stamp of the player coming on, restored if the substitution is undone.
  final int? playerInBenchSince;
  final bool playerInBenchSinceKnown;

  final String? deleteSubstituteId;

  final bool createCard;
  final String? cardPlayerPath;
  final String? cardColor;
  final int? cardMinute;
  final bool cardSentOff;
  final bool cardSinBin;
  final int? cardSinBinStartedAtSeconds;
  final int? cardSlotBefore;
  final String? deleteCardId;
  final String? patchCardId;
  final int? patchCardMinute;
  final bool patchCardMinuteSet;
  final String? patchCardPlayerPath;
  final bool patchSinBinServed;

  final bool createFoul;
  final String? foulPlayerPath;
  final int? foulMinute;
  final String? deleteFoulId;
  final String? patchFoulId;
  final int? patchFoulMinute;
  final String? patchFoulPlayerPath;

  final bool createOpponentGoal;
  final int? opponentGoalMinute;
  final String? deleteOpponentGoalId;
  final String? patchOpponentGoalId;
  final int? patchOpponentGoalMinute;

  /// Absolute opponent score written with a create or a delete.
  final int? opponentScore;

  /// Elapsed match seconds stamped on every player this change sends to the bench.
  final int? benchSinceSeconds;

  /// Squad-document id to a bench stamp. Null deletes the field.
  /// Only these players are touched; everyone else keeps their stamp.
  final Map<String, int?> benchSince;

  /// Squad-document id to a new bench-stint start, without moving the slot.
  final Map<String, int?> benchSinceOnly;

  LiveChange withBenchSince(int seconds) {
    if (slots.isEmpty || benchSinceSeconds != null) return this;
    return LiveChange(
      formation: formation,
      pitchOrientation: pitchOrientation,
      compactPitch: compactPitch,
      slots: slots,
      createGoal: createGoal,
      scorerPath: scorerPath,
      goalMinute: goalMinute,
      patchGoalId: patchGoalId,
      patchPasserPending: patchPasserPending,
      patchPasserPath: patchPasserPath,
      clearPasser: clearPasser,
      deleteGoalId: deleteGoalId,
      createSubstitute: createSubstitute,
      playerInPath: playerInPath,
      playerOutPath: playerOutPath,
      substituteMinute: substituteMinute,
      playerInBenchSince: playerInBenchSince,
      playerInBenchSinceKnown: playerInBenchSinceKnown,
      deleteSubstituteId: deleteSubstituteId,
      createCard: createCard,
      cardPlayerPath: cardPlayerPath,
      cardColor: cardColor,
      cardMinute: cardMinute,
      cardSentOff: cardSentOff,
      cardSinBin: cardSinBin,
      cardSinBinStartedAtSeconds: cardSinBinStartedAtSeconds,
      cardSlotBefore: cardSlotBefore,
      deleteCardId: deleteCardId,
      patchCardId: patchCardId,
      patchCardMinute: patchCardMinute,
      patchCardMinuteSet: patchCardMinuteSet,
      patchCardPlayerPath: patchCardPlayerPath,
      patchSinBinServed: patchSinBinServed,
      createFoul: createFoul,
      foulPlayerPath: foulPlayerPath,
      foulMinute: foulMinute,
      deleteFoulId: deleteFoulId,
      patchFoulId: patchFoulId,
      patchFoulMinute: patchFoulMinute,
      patchFoulPlayerPath: patchFoulPlayerPath,
      createOpponentGoal: createOpponentGoal,
      opponentGoalMinute: opponentGoalMinute,
      deleteOpponentGoalId: deleteOpponentGoalId,
      patchOpponentGoalId: patchOpponentGoalId,
      patchOpponentGoalMinute: patchOpponentGoalMinute,
      opponentScore: opponentScore,
      benchSinceSeconds: seconds,
      benchSince: benchSince,
      benchSinceOnly: benchSinceOnly,
    );
  }
}

class LiveChangeResult {
  const LiveChangeResult({
    this.goalId,
    this.substituteId,
    this.cardId,
    this.foulId,
    this.opponentGoalId,
  });

  final String? goalId;
  final String? substituteId;
  final String? cardId;
  final String? foulId;
  final String? opponentGoalId;
}
