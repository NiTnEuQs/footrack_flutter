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
    this.sinBin = false,
    this.sinBinStartedAtSeconds,
    this.sinBinServed = false,
  });

  final String id;
  final String playerId;
  final CardColor color;
  final int? minute;
  final int createdAtMillis;
  final bool sentOff;
  final int? slotBefore;

  /// Futsal only: the first yellow of the match. The player leaves for two
  /// match minutes, then comes back if the slot is free.
  final bool sinBin;
  final int? sinBinStartedAtSeconds;
  final bool sinBinServed;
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
    required this.sinBin,
    required this.slotBefore,
    required this.slots,
  });

  /// The player leaves the pitch and stays locked until this card is undone.
  final bool sentOff;

  /// Futsal first yellow: two match minutes on the bench, then a return.
  final bool sinBin;
  final int? slotBefore;
  final Map<String, int> slots;

  bool get leavesPitch => sentOff || sinBin;
}

/// Match time a futsal yellow exclusion lasts.
const int sinBinLengthSeconds = 120;

/// A straight red sends the player off on every format.
///
/// The second yellow does too. On futsal the first yellow is a two-minute
/// exclusion, and the second blue counts as a red. On grass a blue card is
/// only a record, and the first yellow leaves the player on the pitch.
CardDecision planCard({
  required PitchFormat format,
  required Map<String, int> slots,
  required String playerId,
  required CardColor color,
  required Iterable<CardColor> existingColors,
}) {
  final yellows =
      existingColors.where((item) => item == CardColor.yellow).length;
  final blues = existingColors.where((item) => item == CardColor.blue).length;
  final secondYellow = color == CardColor.yellow && yellows >= 1;
  final secondBlue =
      format == PitchFormat.futsal && color == CardColor.blue && blues >= 1;
  final sentOff = color == CardColor.red || secondYellow || secondBlue;
  if (sentOff) {
    return CardDecision(
      sentOff: true,
      sinBin: false,
      slotBefore: slots[playerId],
      slots: Map<String, int>.of(slots)..remove(playerId),
    );
  }
  final sinBin = format == PitchFormat.futsal && color == CardColor.yellow;
  if (sinBin) {
    return CardDecision(
      sentOff: false,
      sinBin: true,
      slotBefore: slots[playerId],
      slots: Map<String, int>.of(slots)..remove(playerId),
    );
  }
  return CardDecision(
    sentOff: false,
    sinBin: false,
    slotBefore: null,
    slots: Map<String, int>.of(slots),
  );
}

/// Seconds left on a two-minute exclusion. The clock is match time: a pause
/// freezes [elapsedSeconds], so the countdown freezes with it.
int sinBinRemainingSeconds({
  required int startedAtSeconds,
  required int elapsedSeconds,
}) {
  final spent = elapsedSeconds - startedAtSeconds;
  final safeSpent = spent < 0 ? 0 : spent;
  final left = sinBinLengthSeconds - safeSpent;
  if (left < 0) return 0;
  return left;
}

/// `m:ss` for the exclusion countdown.
String formatSinBinCountdown(int remainingSeconds) {
  final safe = remainingSeconds < 0 ? 0 : remainingSeconds;
  final minutes = safe ~/ 60;
  final seconds = (safe % 60).toString().padLeft(2, "0");
  return "$minutes:$seconds";
}

/// Whole match minutes of the current bench stint.
///
/// Null when the player is on the pitch, sent off, serving a two-minute
/// exclusion, or the match has not started. [benchSinceSeconds] null means
/// they have been on the bench since kickoff.
int? benchStintMinutes({
  required bool onBench,
  required bool sentOff,
  required bool sinBinActive,
  required bool matchStarted,
  required int elapsedSeconds,
  required int? benchSinceSeconds,
}) {
  if (!onBench || sentOff || sinBinActive || !matchStarted) return null;
  final since = benchSinceSeconds ?? 0;
  final delta = elapsedSeconds - since;
  if (delta <= 0) return 0;
  return delta ~/ 60;
}

/// Puts a sent-off or excluded player back on [slotBefore] when that mark is free.
/// A later occupant is left where they are, and the returning player stays off.
Map<String, int> lineupAfterCardUndo({
  required Map<String, int> slots,
  required String playerId,
  required bool sentOff,
  required int? slotBefore,
  bool sinBin = false,
}) {
  if (!sentOff && !sinBin) return Map<String, int>.of(slots);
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

/// Slots a sending-off left empty. A drop onto one of them is refused
/// until that card is undone. A two-minute exclusion does not block the slot.
Set<int> blockedSlotIndexes(Iterable<StoredCard> cards) {
  final blocked = <int>{};
  for (final card in cards) {
    if (!card.sentOff) continue;
    final slot = card.slotBefore;
    if (slot == null) continue;
    blocked.add(slot);
  }
  return blocked;
}

/// How many cards of each colour a player or a match has.
class CardCounts {
  const CardCounts({this.blue = 0, this.yellow = 0, this.red = 0});

  final int blue;
  final int yellow;
  final int red;

  int get total => blue + yellow + red;

  CardCounts operator +(CardCounts other) {
    return CardCounts(
      blue: blue + other.blue,
      yellow: yellow + other.yellow,
      red: red + other.red,
    );
  }
}

CardCounts countCards(Iterable<CardColor> colors) {
  var blue = 0;
  var yellow = 0;
  var red = 0;
  for (final color in colors) {
    switch (color) {
      case CardColor.blue:
        blue += 1;
      case CardColor.yellow:
        yellow += 1;
      case CardColor.red:
        red += 1;
    }
  }
  return CardCounts(blue: blue, yellow: yellow, red: red);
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
