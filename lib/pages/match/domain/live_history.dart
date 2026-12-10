import "package:footrack_front/pages/match/domain/live_lineup.dart";

/// Minute stamped on a live event.
///
/// The first minute of play is `1'`. After that, the value matches the clock
/// minute (`45:30` → 45). A match that has not started has no minute.
int? eventMinute({required bool matchStarted, required Duration elapsed}) {
  if (!matchStarted) return null;
  final safe = elapsed.isNegative ? Duration.zero : elapsed;
  final minutes = safe.inMinutes;
  return minutes == 0 ? 1 : minutes;
}

/// Elapsed minute from the match document, including a running segment.
int? liveEventMinute({
  required bool matchStarted,
  required int storedSeconds,
  required DateTime? segmentStartedAt,
  required bool clockRunning,
  required DateTime now,
}) {
  if (!matchStarted) return null;
  var seconds = storedSeconds;
  if (clockRunning && segmentStartedAt != null) {
    final delta = now.difference(segmentStartedAt).inSeconds;
    if (delta > 0) seconds += delta;
  }
  if (seconds < 0) seconds = 0;
  return eventMinute(
    matchStarted: true,
    elapsed: Duration(seconds: seconds),
  );
}

class StoredGoal {
  const StoredGoal({
    required this.id,
    required this.scorerId,
    required this.passerId,
    required this.passerPending,
    required this.minute,
    required this.createdAtMillis,
    required this.updatedAtMillis,
  });

  final String id;
  final String? scorerId;
  final String? passerId;
  final bool passerPending;
  final int? minute;
  final int createdAtMillis;
  final int updatedAtMillis;
}

class StoredSub {
  const StoredSub({
    required this.id,
    required this.playerInId,
    required this.playerOutId,
    required this.minute,
    required this.createdAtMillis,
  });

  final String id;
  final String playerInId;
  final String playerOutId;
  final int? minute;
  final int createdAtMillis;
}

class StoredPlacement {
  const StoredPlacement({
    required this.id,
    required this.moves,
    required this.sortMillis,
    required this.minute,
    this.formatBefore,
    this.formationBefore,
  });

  final String id;
  final List<PlayerMove> moves;
  final int sortMillis;
  final int? minute;
  final String? formatBefore;
  final String? formationBefore;
}

enum HistoryKind { goal, passer, substitution, placement }

class HistoryRow {
  const HistoryRow({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.minute,
    required this.sortMillis,
    this.goalId,
    this.substituteId,
    this.placementId,
    this.playerInId,
    this.playerOutId,
  });

  final String id;
  final HistoryKind kind;
  final String title;
  final String subtitle;
  final int? minute;
  final int sortMillis;
  final String? goalId;
  final String? substituteId;
  final String? placementId;
  final String? playerInId;
  final String? playerOutId;
}

/// Newest action first. Passes are their own rows so each one can be undone
/// without deleting the goal. A pass chosen with the goal (same timestamp)
/// sorts one millisecond later, so it is undone before the goal.
List<HistoryRow> buildLiveHistory({
  required List<StoredGoal> goals,
  required List<StoredSub> subs,
  required List<StoredPlacement> placements,
  required String Function(String playerId) name,
}) {
  final rows = <HistoryRow>[];
  for (final goal in goals) {
    rows.add(
      HistoryRow(
        id: "goal:${goal.id}",
        kind: HistoryKind.goal,
        title: _goalTitle(goal, name),
        subtitle: _goalSubtitle(goal, name),
        minute: goal.minute,
        sortMillis: goal.createdAtMillis,
        goalId: goal.id,
      ),
    );
    if (goal.scorerId != null && !goal.passerPending) {
      final passSort = goal.updatedAtMillis > goal.createdAtMillis
          ? goal.updatedAtMillis
          : goal.createdAtMillis + 1;
      rows.add(
        HistoryRow(
          id: "passer:${goal.id}",
          kind: HistoryKind.passer,
          title: _passTitle(goal, name),
          subtitle: "But de ${livePlayerName(goal.scorerId, name)}",
          minute: goal.minute,
          sortMillis: passSort,
          goalId: goal.id,
        ),
      );
    }
  }

  for (final sub in subs) {
    rows.add(
      HistoryRow(
        id: "sub:${sub.id}",
        kind: HistoryKind.substitution,
        title: "Entrée de ${livePlayerName(sub.playerInId, name)}",
        subtitle: "Sortie de ${livePlayerName(sub.playerOutId, name)}",
        minute: sub.minute,
        sortMillis: sub.createdAtMillis,
        substituteId: sub.id,
        playerInId: sub.playerInId,
        playerOutId: sub.playerOutId,
      ),
    );
  }

  for (final placement in placements) {
    rows.add(
      HistoryRow(
        id: "placement:${placement.id}",
        kind: HistoryKind.placement,
        title: _placementTitle(placement, name),
        subtitle: placement.formatBefore == null ? "Composition" : "Format",
        minute: placement.minute,
        sortMillis: placement.sortMillis,
        placementId: placement.id,
      ),
    );
  }

  rows.sort((a, b) => b.sortMillis.compareTo(a.sortMillis));
  return rows;
}

String livePlayerName(String? playerId, String Function(String playerId) name) {
  if (playerId == null || playerId.isEmpty) return "—";
  final resolved = name(playerId).trim();
  if (resolved.isEmpty) return "Joueur";
  return resolved;
}

String _goalTitle(StoredGoal goal, String Function(String playerId) name) {
  if (goal.scorerId == null) return "Contre son camp";
  return "But de ${livePlayerName(goal.scorerId, name)}";
}

String _goalSubtitle(StoredGoal goal, String Function(String playerId) name) {
  if (goal.scorerId == null) return "";
  if (goal.passerPending) return "Passeur ?";
  if (goal.passerId != null) {
    return "Passe de ${livePlayerName(goal.passerId, name)}";
  }
  return "Pas de passeur";
}

String _passTitle(StoredGoal goal, String Function(String playerId) name) {
  if (goal.passerId == null) return "Pas de passeur";
  return "Passe de ${livePlayerName(goal.passerId, name)}";
}

String _placementTitle(
  StoredPlacement placement,
  String Function(String playerId) name,
) {
  if (placement.formatBefore != null) return "Changement de format";
  if (placement.moves.length != 1) return "Échange de postes";
  final move = placement.moves.first;
  final player = livePlayerName(move.playerId, name);
  if (move.toSlot == null) return "Banc : $player";
  return "Titulaire : $player";
}
