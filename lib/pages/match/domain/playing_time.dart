import "package:footrack_front/pages/match/domain/live_lineup.dart";

/// A player stepping on or off the pitch at a match minute.
class PresenceEvent {
  const PresenceEvent({
    required this.minute,
    required this.playerId,
    required this.onPitch,
  });

  final int minute;
  final String playerId;

  /// True when the player comes on. False when they leave.
  final bool onPitch;
}

class SubstitutionFact {
  const SubstitutionFact({
    required this.playerInId,
    required this.playerOutId,
    required this.minute,
  });

  final String playerInId;
  final String playerOutId;
  final int minute;
}

class AbsenceFact {
  const AbsenceFact({
    required this.playerId,
    required this.minute,
    required this.sentOff,
    required this.sinBin,
  });

  final String playerId;
  final int minute;
  final bool sentOff;

  /// Two-minute exclusion. The player comes back unless sent off before then.
  final bool sinBin;
}

class LineupPresence {
  const LineupPresence({
    required this.starters,
    required this.events,
  });

  final Set<String> starters;
  final List<PresenceEvent> events;
}

/// Whole minutes each player spent on the pitch.
///
/// [matchMinutes] is the clock at the end of the match. A player who is on
/// at kickoff is in [starters]. [events] are applied in time order; at the
/// same minute a player leaves before another comes on, so a substitution
/// does not count that minute twice.
Map<String, int> playingMinutes({
  required int matchMinutes,
  required Set<String> starters,
  required List<PresenceEvent> events,
}) {
  final end = matchMinutes < 0 ? 0 : matchMinutes;
  final onPitch = <String>{...starters};
  final totals = <String, int>{
    for (final id in starters) id: 0,
  };
  final sorted = [...events]..sort((a, b) {
      final byMinute = a.minute.compareTo(b.minute);
      if (byMinute != 0) return byMinute;
      if (a.onPitch == b.onPitch) return 0;
      return a.onPitch ? 1 : -1;
    });
  var cursor = 0;
  void accrue(int until) {
    final bounded = until < 0 ? 0 : (until > end ? end : until);
    final span = bounded - cursor;
    if (span <= 0) return;
    for (final id in onPitch) {
      totals[id] = (totals[id] ?? 0) + span;
    }
    cursor = bounded;
  }

  for (final event in sorted) {
    accrue(event.minute);
    if (event.onPitch) {
      if (cursor >= end) continue;
      onPitch.add(event.playerId);
      totals.putIfAbsent(event.playerId, () => 0);
    } else {
      onPitch.remove(event.playerId);
    }
  }
  accrue(end);
  return totals;
}

/// Kickoff lineup and the enters/leaves that follow it.
///
/// The kickoff eleven is the final lineup with substitutions undone. A player
/// sent off or excluded, who is no longer on the sheet and did not come on
/// as a substitute, is put back among the starters. An exclusion lasts
/// [sinBinMinutes] and does not count as time on the pitch. A send-off before
/// the end of that exclusion cancels the return.
LineupPresence presenceFromFacts({
  required Map<String, int> endSlots,
  required List<SubstitutionFact> substitutions,
  required List<AbsenceFact> absences,
  int sinBinMinutes = 2,
}) {
  final orderedSubs = [...substitutions]
    ..sort((a, b) => a.minute.compareTo(b.minute));
  var slots = Map<String, int>.of(endSlots);
  for (final sub in orderedSubs.reversed) {
    slots = undoSubstitution(slots, sub.playerInId, sub.playerOutId);
  }
  final cameOn = orderedSubs.map((sub) => sub.playerInId).toSet();
  final starters = slots.keys.toSet();
  for (final absence in absences) {
    if (!absence.sentOff && !absence.sinBin) continue;
    if (cameOn.contains(absence.playerId)) continue;
    starters.add(absence.playerId);
  }

  final sentOffAt = <String, int>{};
  for (final absence in absences) {
    if (!absence.sentOff) continue;
    final previous = sentOffAt[absence.playerId];
    if (previous == null || absence.minute < previous) {
      sentOffAt[absence.playerId] = absence.minute;
    }
  }

  final events = <PresenceEvent>[
    for (final sub in orderedSubs) ...[
      PresenceEvent(
        minute: sub.minute,
        playerId: sub.playerOutId,
        onPitch: false,
      ),
      PresenceEvent(
        minute: sub.minute,
        playerId: sub.playerInId,
        onPitch: true,
      ),
    ],
  ];
  for (final absence in absences) {
    if (absence.sentOff) {
      events.add(
        PresenceEvent(
          minute: absence.minute,
          playerId: absence.playerId,
          onPitch: false,
        ),
      );
    }
    if (!absence.sinBin) continue;
    events.add(
      PresenceEvent(
        minute: absence.minute,
        playerId: absence.playerId,
        onPitch: false,
      ),
    );
    final backAt = absence.minute + sinBinMinutes;
    final offAt = sentOffAt[absence.playerId];
    if (offAt != null && offAt <= backAt) continue;
    events.add(
      PresenceEvent(
        minute: backAt,
        playerId: absence.playerId,
        onPitch: true,
      ),
    );
  }
  return LineupPresence(starters: starters, events: events);
}
