import "package:footrack_front/pages/match/domain/live_lineup.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";

/// A card shown beside a player and stored on the match.
enum CardColor {
  blue,
  yellow,
  red,
}

extension CardColorDetails on CardColor {
  String get storageValue {
    switch (this) {
      case CardColor.blue:
        return "blue";
      case CardColor.yellow:
        return "yellow";
      case CardColor.red:
        return "red";
    }
  }

  String get label {
    switch (this) {
      case CardColor.blue:
        return "Bleu";
      case CardColor.yellow:
        return "Jaune";
      case CardColor.red:
        return "Rouge";
    }
  }

  String get historyTitle {
    switch (this) {
      case CardColor.blue:
        return "Carton bleu";
      case CardColor.yellow:
        return "Carton jaune";
      case CardColor.red:
        return "Carton rouge";
    }
  }
}

CardColor? cardColorFromStorage(String? raw) {
  switch (raw) {
    case "blue":
      return CardColor.blue;
    case "yellow":
      return CardColor.yellow;
    case "red":
      return CardColor.red;
    default:
      return null;
  }
}

/// Grass keeps yellow and red. Futsal adds the blue card.
List<CardColor> cardColorsFor(PitchFormat format) {
  switch (format) {
    case PitchFormat.futsal:
      return const [CardColor.blue, CardColor.yellow, CardColor.red];
    case PitchFormat.grass:
      return const [CardColor.yellow, CardColor.red];
  }
}

class StoredCard {
  const StoredCard({
    required this.id,
    required this.playerId,
    required this.color,
    required this.minute,
    required this.createdAtMillis,
    required this.sentOff,
    this.slotBefore,
  });

  final String id;
  final String playerId;
  final CardColor color;
  final int? minute;
  final int createdAtMillis;
  final bool sentOff;
  final int? slotBefore;
}

class StoredFoul {
  const StoredFoul({
    required this.id,
    required this.playerId,
    required this.minute,
    required this.createdAtMillis,
  });

  final String id;
  final String playerId;
  final int? minute;
  final int createdAtMillis;
}

class CardDecision {
  const CardDecision({
    required this.sentOff,
    required this.slotBefore,
    required this.slots,
  });

  /// The player leaves the pitch and stays locked until this card is undone.
  final bool sentOff;
  final int? slotBefore;
  final Map<String, int> slots;
}

/// A straight red, or the second yellow of the match, sends the player off.
///
/// The blue card is only a record: the player stays on the pitch. There is no
/// sin-bin timer. [existingColors] are the cards this player already has.
CardDecision planCard({
  required Map<String, int> slots,
  required String playerId,
  required CardColor color,
  required Iterable<CardColor> existingColors,
}) {
  final yellows =
      existingColors.where((item) => item == CardColor.yellow).length;
  final sentOff =
      color == CardColor.red || (color == CardColor.yellow && yellows >= 1);
  if (!sentOff) {
    return CardDecision(
      sentOff: false,
      slotBefore: null,
      slots: Map<String, int>.of(slots),
    );
  }
  return CardDecision(
    sentOff: true,
    slotBefore: slots[playerId],
    slots: Map<String, int>.of(slots)..remove(playerId),
  );
}

/// Puts a sent-off player back on [slotBefore] when that mark is free.
/// A later occupant is left where they are, and the returning player stays off.
Map<String, int> lineupAfterCardUndo({
  required Map<String, int> slots,
  required String playerId,
  required bool sentOff,
  required int? slotBefore,
}) {
  if (!sentOff) return Map<String, int>.of(slots);
  final slot = slotBefore;
  if (slot == null) return Map<String, int>.of(slots);
  if (occupantOf(slots, slot) != null) return Map<String, int>.of(slots);
  return Map<String, int>.of(slots)..[playerId] = slot;
}

List<CardColor> colorsOf(Iterable<StoredCard> cards, String playerId) {
  final own = cards.where((card) => card.playerId == playerId).toList()
    ..sort((a, b) => a.createdAtMillis.compareTo(b.createdAtMillis));
  return own.map((card) => card.color).toList();
}

Set<String> sentOffPlayerIds(Iterable<StoredCard> cards) {
  return cards
      .where((card) => card.sentOff)
      .map((card) => card.playerId)
      .toSet();
}

Map<String, int> foulsByPlayer(Iterable<StoredFoul> fouls) {
  final counts = <String, int>{};
  for (final foul in fouls) {
    counts[foul.playerId] = (counts[foul.playerId] ?? 0) + 1;
  }
  return counts;
}

int teamFoulCount(Iterable<StoredFoul> fouls) => fouls.length;
