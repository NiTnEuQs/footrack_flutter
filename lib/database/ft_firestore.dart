import "package:cloud_firestore/cloud_firestore.dart";
import "package:footrack_front/database/live_change.dart";
import "package:footrack_front/models/account.dart";
import "package:footrack_front/models/club.dart";
import "package:footrack_front/models/goal.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/models/match_card.dart";
import "package:footrack_front/models/match_foul.dart";
import "package:footrack_front/models/opponent.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/models/season.dart";
import "package:footrack_front/models/squad_player.dart";
import "package:footrack_front/models/substitute.dart";

class DatabaseFirestore {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance; // Create an instance of Firebase Firestore.

  // Add a Season
  Future<bool> addNewSeason(String? clubId, Season m) async {
    if (clubId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .add({
        SeasonKey.name.value: m.name,
        SeasonKey.teamName.value: m.teamName,
        SeasonKey.from.value: m.from,
        SeasonKey.to.value: m.to,
        SeasonKey.pitchFormat.value: m.pitchFormat,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Match
  Future<bool> addNewMatch(String? clubId, String? seasonId, Match m) async {
    if (clubId == null || seasonId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .add({
        MatchKey.type.value: m.type,
        MatchKey.opponent.value: m.opponent,
        MatchKey.date.value: m.date,
        MatchKey.scoreOpponent.value: m.scoreOpponent,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Squad Player
  Future<bool> addNewSquadPlayer(
      String? clubId, String? seasonId, String? matchId, SquadPlayer sp) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("squad")
          .add({
        SquadPlayerKey.player.value: sp.player,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Goal
  Future<bool> addNewGoal(
      String? clubId, String? seasonId, String? matchId, Goal m) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("goals")
          .add({
        GoalKey.scorer.value: m.scorer,
        GoalKey.passer.value: m.passer,
        GoalKey.time.value: m.time,
        "passerPending": m.passerPending,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Substitute
  Future<bool> addNewSubstitute(
      String? clubId, String? seasonId, String? matchId, Substitute m) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("substitutes")
          .add({
        SubstituteKey.playerIn.value: m.playerIn,
        SubstituteKey.playerOut.value: m.playerOut,
        SubstituteKey.time.value: m.time,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add an Opponent
  Future<bool> addNewOpponent(
      String? clubId, String? seasonId, Opponent m) async {
    if (clubId == null || seasonId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("opponents")
          .add({
        OpponentKey.name.value: m.name,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Player
  Future<String?> addNewPlayer(
      String? clubId, String? seasonId, Player m) async {
    if (clubId == null || seasonId == null) return null;

    try {
      final created = await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("players")
          .add({
        PlayerKey.name.value: m.name,
        PlayerKey.role.value: m.role,
        PlayerKey.status.value: m.status,
        PlayerKey.birthdate.value: m.birthdate,
        PlayerKey.photoUrl.value: m.photoUrl,
      });
      return created.id;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Season
  Future<bool> removeSeason(String? clubId, String seasonId) async {
    if (clubId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Match
  Future<bool> removeMatch(
      String? clubId, String? seasonId, String matchId) async {
    if (clubId == null || seasonId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Squad Player
  Future<bool> removeSquadPlayer(String? clubId, String? seasonId,
      String? matchId, String squadPlayerId) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("squad")
          .doc(squadPlayerId)
          .delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Goal
  Future<bool> removeGoal(
      String? clubId, String? seasonId, String? matchId, String goalId) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("goals")
          .doc(goalId)
          .delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Substitute
  Future<bool> removeSubstitute(String? clubId, String? seasonId,
      String? matchId, String substituteId) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("substitutes")
          .doc(substituteId)
          .delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove an Opponent
  Future<bool> removeOpponent(
      String? clubId, String? seasonId, String opponentId) async {
    if (clubId == null || seasonId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("opponents")
          .doc(opponentId)
          .delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Player
  Future<bool> removePlayer(
      String? clubId, String? seasonId, String playerId) async {
    if (clubId == null || seasonId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("players")
          .doc(playerId)
          .delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Season
  Future<bool> editSeason(String? clubId, String seasonId, Season s) async {
    if (clubId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .update({
        SeasonKey.name.value: s.name,
        SeasonKey.teamName.value: s.teamName,
        SeasonKey.from.value: s.from,
        SeasonKey.to.value: s.to,
        SeasonKey.pitchFormat.value: s.pitchFormat,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Match
  Future<bool> editMatch(
      String? clubId, String? seasonId, String matchId, Match m) async {
    if (clubId == null || seasonId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .update({
        MatchKey.type.value: m.type,
        MatchKey.opponent.value: m.opponent,
        MatchKey.date.value: m.date,
        MatchKey.scoreOpponent.value: m.scoreOpponent,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Squad Player
  Future<bool> editSquadPlayer(String? clubId, String? seasonId,
      String? matchId, String squadPlayerId, SquadPlayer sp) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("squad")
          .doc(squadPlayerId)
          .update({
        SquadPlayerKey.player.value: sp.player,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Goal
  Future<bool> editGoal(String? clubId, String? seasonId, String? matchId,
      String goalId, Goal m) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("goals")
          .doc(goalId)
          .update({
        GoalKey.scorer.value: m.scorer,
        GoalKey.passer.value: m.passer,
        GoalKey.time.value: m.time,
        "passerPending": m.passerPending,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Substitute
  Future<bool> editSubstitute(String? clubId, String? seasonId, String? matchId,
      String substituteId, Substitute m) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .collection("substitutes")
          .doc(substituteId)
          .update({
        SubstituteKey.playerIn.value: m.playerIn,
        SubstituteKey.playerOut.value: m.playerOut,
        SubstituteKey.time.value: m.time,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit an Opponent
  Future<bool> editOpponent(
      String? clubId, String? seasonId, String opponentId, Opponent m) async {
    if (clubId == null || seasonId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("opponents")
          .doc(opponentId)
          .update({
        OpponentKey.name.value: m.name,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Player
  Future<bool> editPlayer(
      String? clubId, String? seasonId, String playerId, Player m) async {
    if (clubId == null || seasonId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("players")
          .doc(playerId)
          .update({
        PlayerKey.name.value: m.name,
        PlayerKey.role.value: m.role,
        PlayerKey.status.value: m.status,
        PlayerKey.birthdate.value: m.birthdate,
        PlayerKey.photoUrl.value: m.photoUrl,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Update an Opponent Goal
  Future<bool> updateOpponentGoal(String? clubId, String? seasonId,
      String? matchId, int? newOpponentGoal) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .update({"scoreOpponent": newOpponentGoal});
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Club
  Future<bool> addNewClub(Club c, String? userId) async {
    if (userId == null) return false;

    try {
      final batch = _firestore.batch();

      // Create the club
      final clubRef = _firestore.collection("clubs").doc();
      batch.set(clubRef, {
        ClubKey.teamName.value: c.teamName,
      });

      // Create the account_club relationship with admin role
      final accountClubRef = clubRef.collection("accounts").doc(userId);
      batch.set(accountClubRef, {
        AccountKey.role.value: "admin",
      });

      await batch.commit();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Club
  Future<bool> removeClub(String clubId) async {
    try {
      await _firestore.collection("clubs").doc(clubId).delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Persist a clock transition. Ticks stay on the device; this writes only
  // when the match is started, paused, resumed, or stopped.
  // [segmentStartedAt] is set while a half is running so a later open can
  // recover the elapsed time. It is removed when the clock is paused or stopped.
  Future<bool> updateMatchClock(
    String? clubId,
    String? seasonId,
    String? matchId,
    String status,
    int elapsedSeconds,
    DateTime? segmentStartedAt, {
    int? halfBreakSeconds,
  }) async {
    if (clubId == null || seasonId == null || matchId == null) return false;

    try {
      final data = <String, dynamic>{
        "status": status,
        "time": elapsedSeconds,
        "clockAnchor": segmentStartedAt == null
            ? FieldValue.delete()
            : Timestamp.fromDate(segmentStartedAt),
      };
      // Written once, when the break starts. Later transitions leave it so
      // the history row survives the jump to 25:00 or 45:00.
      if (halfBreakSeconds != null) {
        data["halfBreakSeconds"] = halfBreakSeconds;
      }
      await _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId)
          .update(data);
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  /// Writes a live lineup change in one batch: tactics, slots, goal, substitute.
  Future<LiveChangeResult?> commitLiveChange(
    String? clubId,
    String? seasonId,
    String? matchId,
    LiveChange change,
  ) async {
    if (clubId == null || seasonId == null || matchId == null) return null;

    try {
      final matchRef = _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId)
          .collection("matchs")
          .doc(matchId);
      final batch = _firestore.batch();
      final now = Timestamp.fromDate(DateTime.now());
      String? goalId;
      String? substituteId;
      String? cardId;
      String? foulId;
      String? opponentGoalId;

      final tactics = <String, dynamic>{};
      if (change.formation != null) tactics["formation"] = change.formation;
      if (change.pitchOrientation != null) {
        tactics["pitchOrientation"] = change.pitchOrientation;
      }
      if (change.compactPitch != null) {
        tactics["compactPitch"] = change.compactPitch;
      }
      if (tactics.isNotEmpty) batch.update(matchRef, tactics);

      change.slots.forEach((squadId, slot) {
        final data = <String, dynamic>{
          "slot": slot ?? FieldValue.delete(),
        };
        if (slot != null) {
          data["benchSince"] = FieldValue.delete();
        } else if (change.benchSince.containsKey(squadId)) {
          final since = change.benchSince[squadId];
          data["benchSince"] = since ?? FieldValue.delete();
        }
        batch.update(matchRef.collection("squad").doc(squadId), data);
      });

      change.benchSinceOnly.forEach((squadId, since) {
        batch.update(matchRef.collection("squad").doc(squadId), {
          "benchSince": since ?? FieldValue.delete(),
        });
      });

      if (change.opponentScore != null) {
        batch.update(matchRef, {"scoreOpponent": change.opponentScore});
      }

      if (change.createGoal) {
        final scorerPath = change.scorerPath;
        if (scorerPath == null || scorerPath.isEmpty) return null;
        final goalRef = matchRef.collection("goals").doc();
        goalId = goalRef.id;
        final data = <String, dynamic>{
          GoalKey.scorer.value: _firestore.doc(scorerPath),
          "passerPending": true,
          "createdAt": now,
          "updatedAt": now,
        };
        final minute = change.goalMinute;
        if (minute != null) data[GoalKey.time.value] = minute;
        batch.set(goalRef, data);
      }

      final patchGoalId = change.patchGoalId;
      if (patchGoalId != null) {
        final data = <String, dynamic>{
          "updatedAt": now,
        };
        final pending = change.patchPasserPending;
        if (pending != null) data["passerPending"] = pending;
        if (change.clearPasser) {
          data[GoalKey.passer.value] = FieldValue.delete();
        } else if (change.patchPasserPath != null) {
          data[GoalKey.passer.value] = _firestore.doc(change.patchPasserPath!);
        }
        batch.update(matchRef.collection("goals").doc(patchGoalId), data);
      }

      final deleteGoalId = change.deleteGoalId;
      if (deleteGoalId != null) {
        batch.delete(matchRef.collection("goals").doc(deleteGoalId));
      }

      if (change.createSubstitute) {
        final playerInPath = change.playerInPath;
        final playerOutPath = change.playerOutPath;
        if (playerInPath == null || playerOutPath == null) return null;
        final subRef = matchRef.collection("substitutes").doc();
        substituteId = subRef.id;
        final data = <String, dynamic>{
          SubstituteKey.playerIn.value: _firestore.doc(playerInPath),
          SubstituteKey.playerOut.value: _firestore.doc(playerOutPath),
          "createdAt": now,
          "updatedAt": now,
        };
        final minute = change.substituteMinute;
        if (minute != null) data[SubstituteKey.time.value] = minute;
        if (change.playerInBenchSinceKnown) {
          data["playerInBenchSinceKnown"] = true;
          final since = change.playerInBenchSince;
          if (since != null) data["playerInBenchSince"] = since;
        }
        batch.set(subRef, data);
      }

      final deleteSubstituteId = change.deleteSubstituteId;
      if (deleteSubstituteId != null) {
        batch
            .delete(matchRef.collection("substitutes").doc(deleteSubstituteId));
      }

      if (change.createCard) {
        final playerPath = change.cardPlayerPath;
        final color = change.cardColor;
        if (playerPath == null || playerPath.isEmpty || color == null)
          return null;
        final cardRef = matchRef.collection("cards").doc();
        cardId = cardRef.id;
        final data = <String, dynamic>{
          MatchCardKey.player.value: _firestore.doc(playerPath),
          "color": color,
          "sentOff": change.cardSentOff,
          "sinBin": change.cardSinBin,
          "createdAt": now,
          "updatedAt": now,
        };
        final minute = change.cardMinute;
        if (minute != null) data[MatchCardKey.time.value] = minute;
        final slotBefore = change.cardSlotBefore;
        if (slotBefore != null) data["slotBefore"] = slotBefore;
        final started = change.cardSinBinStartedAtSeconds;
        if (started != null) data["sinBinStartedAt"] = started;
        batch.set(cardRef, data);
      }

      final patchCardId = change.patchCardId;
      if (patchCardId != null) {
        final data = <String, dynamic>{"updatedAt": now};
        if (change.patchCardMinuteSet) {
          final minute = change.patchCardMinute;
          data[MatchCardKey.time.value] = minute ?? FieldValue.delete();
        }
        final cardPlayerPath = change.patchCardPlayerPath;
        if (cardPlayerPath != null && cardPlayerPath.isNotEmpty) {
          data[MatchCardKey.player.value] = _firestore.doc(cardPlayerPath);
        }
        if (change.patchSinBinServed) data["sinBinServed"] = true;
        batch.update(matchRef.collection("cards").doc(patchCardId), data);
      }

      final deleteCardId = change.deleteCardId;
      if (deleteCardId != null) {
        batch.delete(matchRef.collection("cards").doc(deleteCardId));
      }

      if (change.createFoul) {
        final playerPath = change.foulPlayerPath;
        if (playerPath == null || playerPath.isEmpty) return null;
        final foulRef = matchRef.collection("fouls").doc();
        foulId = foulRef.id;
        final data = <String, dynamic>{
          MatchFoulKey.player.value: _firestore.doc(playerPath),
          "createdAt": now,
          "updatedAt": now,
        };
        final minute = change.foulMinute;
        if (minute != null) data[MatchFoulKey.time.value] = minute;
        batch.set(foulRef, data);
      }

      final deleteFoulId = change.deleteFoulId;
      if (deleteFoulId != null) {
        batch.delete(matchRef.collection("fouls").doc(deleteFoulId));
      }

      final patchFoulId = change.patchFoulId;
      if (patchFoulId != null) {
        final minute = change.patchFoulMinute;
        final data = <String, dynamic>{
          "updatedAt": now,
          MatchFoulKey.time.value: minute ?? FieldValue.delete(),
        };
        final foulPlayerPath = change.patchFoulPlayerPath;
        if (foulPlayerPath != null && foulPlayerPath.isNotEmpty) {
          data[MatchFoulKey.player.value] = _firestore.doc(foulPlayerPath);
        }
        batch.update(matchRef.collection("fouls").doc(patchFoulId), data);
      }

      if (change.createOpponentGoal) {
        final goalRef = matchRef.collection("opponentGoals").doc();
        opponentGoalId = goalRef.id;
        final data = <String, dynamic>{
          "createdAt": now,
          "updatedAt": now,
        };
        final minute = change.opponentGoalMinute;
        if (minute != null) data["time"] = minute;
        batch.set(goalRef, data);
      }

      final deleteOpponentGoalId = change.deleteOpponentGoalId;
      if (deleteOpponentGoalId != null) {
        batch.delete(
          matchRef.collection("opponentGoals").doc(deleteOpponentGoalId),
        );
      }

      final patchOpponentGoalId = change.patchOpponentGoalId;
      if (patchOpponentGoalId != null) {
        final minute = change.patchOpponentGoalMinute;
        batch.update(
          matchRef.collection("opponentGoals").doc(patchOpponentGoalId),
          {
            "updatedAt": now,
            "time": minute ?? FieldValue.delete(),
          },
        );
      }

      final hasWrite = tactics.isNotEmpty ||
          change.slots.isNotEmpty ||
          change.createGoal ||
          patchGoalId != null ||
          deleteGoalId != null ||
          change.createSubstitute ||
          deleteSubstituteId != null ||
          change.createCard ||
          deleteCardId != null ||
          change.createFoul ||
          deleteFoulId != null ||
          patchCardId != null ||
          patchFoulId != null ||
          change.createOpponentGoal ||
          deleteOpponentGoalId != null ||
          patchOpponentGoalId != null ||
          change.opponentScore != null ||
          change.benchSince.isNotEmpty ||
          change.benchSinceOnly.isNotEmpty;
      if (!hasWrite) return const LiveChangeResult();

      await batch.commit();
      return LiveChangeResult(
        goalId: goalId,
        substituteId: substituteId,
        cardId: cardId,
        foulId: foulId,
        opponentGoalId: opponentGoalId,
      );
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Club
  Future<bool> editClub(String clubId, Club c) async {
    try {
      await _firestore.collection("clubs").doc(clubId).update(c.toData());
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  /// Copies the season document at [seasonId] inside [clubId].
  ///
  /// [keepPlayers], [keepMatches] and [keepOpponents] are independent.
  /// A kept match is copied with its squad, goals, substitutes, cards and fouls.
  /// References are retargeted onto copied players or opponents when that
  /// collection is kept,
  /// and left pointing at the source documents otherwise.
  Future<bool> duplicateSeason(
    String? clubId,
    String seasonId, {
    required bool keepPlayers,
    required bool keepMatches,
    required bool keepOpponents,
  }) async {
    if (clubId == null || clubId.isEmpty || seasonId.isEmpty) return false;

    try {
      final sourceRef = _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc(seasonId);
      final sourceSnap = await sourceRef.get();
      if (!sourceSnap.exists) return false;

      final seasonData = sourceSnap.data();
      if (seasonData == null) return false;

      final copiedSeason = Map<String, dynamic>.from(seasonData);
      final name = copiedSeason["name"];
      if (name is String && name.trim().isNotEmpty) {
        copiedSeason["name"] = "$name (copie)";
      }

      final newSeasonRef = _firestore
          .collection("clubs")
          .doc(clubId)
          .collection("seasons")
          .doc();
      final batch = _SeasonCopyBatch(_firestore);
      await batch.set(newSeasonRef, copiedSeason);

      final copiedByPath = <String, DocumentReference<Map<String, dynamic>>>{};

      if (keepPlayers) {
        await _copySeasonCollection(
          source: sourceRef.collection("players"),
          target: newSeasonRef.collection("players"),
          batch: batch,
          copiedByPath: copiedByPath,
        );
      }

      if (keepOpponents) {
        await _copySeasonCollection(
          source: sourceRef.collection("opponents"),
          target: newSeasonRef.collection("opponents"),
          batch: batch,
          copiedByPath: copiedByPath,
        );
      }

      if (keepMatches) {
        await _copySeasonMatches(
          sourceSeasonRef: sourceRef,
          newSeasonRef: newSeasonRef,
          batch: batch,
          copiedByPath: copiedByPath,
        );
      }

      await batch.commit();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  Future<void> _copySeasonCollection({
    required CollectionReference<Map<String, dynamic>> source,
    required CollectionReference<Map<String, dynamic>> target,
    required _SeasonCopyBatch batch,
    required Map<String, DocumentReference<Map<String, dynamic>>> copiedByPath,
  }) async {
    final snapshot = await source.get();
    for (final doc in snapshot.docs) {
      final newRef = target.doc();
      copiedByPath[doc.reference.path] = newRef;
      await batch.set(newRef, Map<String, dynamic>.from(doc.data()));
    }
  }

  Future<void> _copySeasonMatches({
    required DocumentReference<Map<String, dynamic>> sourceSeasonRef,
    required DocumentReference<Map<String, dynamic>> newSeasonRef,
    required _SeasonCopyBatch batch,
    required Map<String, DocumentReference<Map<String, dynamic>>> copiedByPath,
  }) async {
    final matches = await sourceSeasonRef.collection("matchs").get();
    for (final matchDoc in matches.docs) {
      final matchData = Map<String, dynamic>.from(matchDoc.data());
      _retargetReference(matchData, "opponent", copiedByPath);

      final newMatchRef = newSeasonRef.collection("matchs").doc();
      await batch.set(newMatchRef, matchData);

      final goals = await matchDoc.reference.collection("goals").get();
      for (final goalDoc in goals.docs) {
        final goalData = Map<String, dynamic>.from(goalDoc.data());
        _retargetReference(goalData, "scorer", copiedByPath);
        _retargetReference(goalData, "passer", copiedByPath);
        await batch.set(newMatchRef.collection("goals").doc(), goalData);
      }

      final substitutes =
          await matchDoc.reference.collection("substitutes").get();
      for (final substituteDoc in substitutes.docs) {
        final substituteData = Map<String, dynamic>.from(substituteDoc.data());
        _retargetReference(substituteData, "playerIn", copiedByPath);
        _retargetReference(substituteData, "playerOut", copiedByPath);
        await batch.set(
          newMatchRef.collection("substitutes").doc(),
          substituteData,
        );
      }

      final squad = await matchDoc.reference.collection("squad").get();
      for (final squadDoc in squad.docs) {
        final squadData = Map<String, dynamic>.from(squadDoc.data());
        _retargetReference(squadData, "player", copiedByPath);
        await batch.set(newMatchRef.collection("squad").doc(), squadData);
      }

      final cards = await matchDoc.reference.collection("cards").get();
      for (final cardDoc in cards.docs) {
        final cardData = Map<String, dynamic>.from(cardDoc.data());
        _retargetReference(cardData, "player", copiedByPath);
        await batch.set(newMatchRef.collection("cards").doc(), cardData);
      }

      final fouls = await matchDoc.reference.collection("fouls").get();
      for (final foulDoc in fouls.docs) {
        final foulData = Map<String, dynamic>.from(foulDoc.data());
        _retargetReference(foulData, "player", copiedByPath);
        await batch.set(newMatchRef.collection("fouls").doc(), foulData);
      }

      final opponentGoals =
          await matchDoc.reference.collection("opponentGoals").get();
      for (final goalDoc in opponentGoals.docs) {
        final goalData = Map<String, dynamic>.from(goalDoc.data());
        await batch.set(
            newMatchRef.collection("opponentGoals").doc(), goalData);
      }
    }
  }

  void _retargetReference(
    Map<String, dynamic> data,
    String field,
    Map<String, DocumentReference<Map<String, dynamic>>> copiedByPath,
  ) {
    final value = data[field];
    if (value is DocumentReference) {
      final copied = copiedByPath[value.path];
      if (copied != null) data[field] = copied;
    }
  }
}

/// Commits season-copy writes in chunks. Firestore batches accept at most 500 operations.
class _SeasonCopyBatch {
  _SeasonCopyBatch(this._firestore);

  final FirebaseFirestore _firestore;
  WriteBatch? _batch;
  int _operationCount = 0;

  static const int _maxOperations = 450;

  Future<void> set(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> data,
  ) async {
    _batch ??= _firestore.batch();
    _batch!.set(ref, data);
    _operationCount += 1;
    if (_operationCount >= _maxOperations) {
      await commit();
    }
  }

  Future<void> commit() async {
    final pending = _batch;
    final count = _operationCount;
    _batch = null;
    _operationCount = 0;
    if (pending == null || count == 0) return;
    await pending.commit();
  }
}
