/// One atomic write from the live lineup tab.
///
/// Slot values are squad-document ids. A null slot removes the field so the
/// player returns to the bench.
class LiveChange {
  const LiveChange({
    this.formation,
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
    this.deleteSubstituteId,
    this.createCard = false,
    this.cardPlayerPath,
    this.cardColor,
    this.cardMinute,
    this.cardSentOff = false,
    this.cardSlotBefore,
    this.deleteCardId,
    this.createFoul = false,
    this.foulPlayerPath,
    this.foulMinute,
    this.deleteFoulId,
  });

  final String? formation;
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
  final String? deleteSubstituteId;

  final bool createCard;
  final String? cardPlayerPath;
  final String? cardColor;
  final int? cardMinute;
  final bool cardSentOff;
  final int? cardSlotBefore;
  final String? deleteCardId;

  final bool createFoul;
  final String? foulPlayerPath;
  final int? foulMinute;
  final String? deleteFoulId;
}

class LiveChangeResult {
  const LiveChangeResult({
    this.goalId,
    this.substituteId,
    this.cardId,
    this.foulId,
  });

  final String? goalId;
  final String? substituteId;
  final String? cardId;
  final String? foulId;
}
