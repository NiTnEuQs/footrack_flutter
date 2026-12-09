import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:footrack_front/models/goal.dart';
import 'package:footrack_front/models/match.dart';
import 'package:footrack_front/models/opponent.dart';
import 'package:footrack_front/models/player.dart';
import 'package:footrack_front/models/season.dart';
import 'package:footrack_front/models/substitute.dart';

class DatabaseFirestore {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance; // Create an instance of Firebase Firestore.

  // Add a Season
  Future<bool> addNewSeason(Season m) async {
    try {
      await _firestore.collection('seasons').add({
        'name': m.name,
        'teamName': m.teamName,
        'from': m.from,
        'to': m.to,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Match
  Future<bool> addNewMatch(String? seasonId, Match m) async {
    if (seasonId == null) return false;

    var opponents = _firestore.collection('seasons').doc(seasonId).collection("matchs");
    try {
      await opponents.add({
        'type': m.type,
        'opponent': m.opponent,
        'date': m.date,
        'scoreOpponent': m.scoreOpponent,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Goal
  Future<bool> addNewGoal(String? seasonId, String? matchId, Goal m) async {
    if (seasonId == null) return false;

    var goals = _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).collection("goals");
    try {
      await goals.add({
        'scorer': m.scorer,
        'passer': m.passer,
        'time': m.time,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Substitute
  Future<bool> addNewSubstitute(String? seasonId, String? matchId, Substitute m) async {
    if (seasonId == null) return false;

    var goals = _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).collection("substitutes");
    try {
      await goals.add({
        'playerIn': m.playerIn,
        'playerOut': m.playerOut,
        'time': m.time,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add an Opponent
  Future<bool> addNewOpponent(String? seasonId, Opponent m) async {
    if (seasonId == null) return false;

    var opponents = _firestore.collection('seasons').doc(seasonId).collection("opponents");
    try {
      await opponents.add({
        'name': m.name,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Add a Player
  Future<bool> addNewPlayer(String? seasonId, Player m) async {
    if (seasonId == null) return false;

    var players = _firestore.collection('seasons').doc(seasonId).collection("players");
    try {
      await players.add({
        'name': m.name,
        'role': m.role,
        'status': m.status,
        'birthdate': m.birthdate,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Season
  Future<bool> removeSeason(String seasonId) async {
    try {
      await _firestore.collection('seasons').doc(seasonId).delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Match
  Future<bool> removeMatch(String? seasonId, String matchId) async {
    if (seasonId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Goal
  Future<bool> removeGoal(String? seasonId, String? matchId, String goalId) async {
    if (seasonId == null) return false;
    if (matchId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).collection("goals").doc(goalId).delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Substitute
  Future<bool> removeSubstitute(String? seasonId, String? matchId, String substituteId) async {
    if (seasonId == null) return false;
    if (matchId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).collection("substitutes").doc(substituteId).delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove an Opponent
  Future<bool> removeOpponent(String? seasonId, String opponentId) async {
    if (seasonId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("opponents").doc(opponentId).delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Remove a Player
  Future<bool> removePlayer(String? seasonId, String playerId) async {
    if (seasonId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("players").doc(playerId).delete();
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Season
  Future<bool> editSeason(Season m, String seasonId) async {
    try {
      await _firestore.collection('seasons').doc(seasonId).update({
        'name': m.name,
        'teamName': m.teamName,
        'from': m.from,
        'to': m.to,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Match
  Future<bool> editMatch(String? seasonId, String matchId, Match m) async {
    if (seasonId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).update({
        'type': m.type,
        'opponent': m.opponent,
        'date': m.date,
        'scoreOpponent': m.scoreOpponent,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Goal
  Future<bool> editGoal(String? seasonId, String? matchId, String goalId, Goal m) async {
    if (seasonId == null) return false;
    if (matchId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).collection("goals").doc(goalId).update({
        'scorer': m.scorer,
        'passer': m.passer,
        'time': m.time,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Substitute
  Future<bool> editSubstitute(String? seasonId, String? matchId, String substituteId, Substitute m) async {
    if (seasonId == null) return false;
    if (matchId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).collection("substitutes").doc(substituteId).update({
        'playerIn': m.playerIn,
        'playerOut': m.playerOut,
        'time': m.time,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit an Opponent
  Future<bool> editOpponent(String? seasonId, String opponentId, Opponent m) async {
    if (seasonId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("opponents").doc(opponentId).update({
        'name': m.name,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Edit a Player
  Future<bool> editPlayer(String? seasonId, String playerId, Player m) async {
    if (seasonId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("players").doc(playerId).update({
        'name': m.name,
        'role': m.role,
        'status': m.status,
        'birthdate': m.birthdate,
      });
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  // Update an Opponent Goal
  Future<bool> updateOpponentGoal(String? seasonId, String? matchId, int? newOpponentGoal) async {
    if (seasonId == null) return false;
    if (matchId == null) return false;

    try {
      await _firestore.collection('seasons').doc(seasonId).collection("matchs").doc(matchId).update({'scoreOpponent': newOpponentGoal});
      return true;
    } catch (e) {
      return Future.error(e);
    }
  }

  /// Copies the season document at [seasonId].
  ///
  /// [keepPlayers], [keepMatches] and [keepOpponents] are independent.
  /// A kept match is copied with its goals and substitutes. References are
  /// retargeted onto copied players or opponents when that collection is kept,
  /// and left pointing at the source documents otherwise.
  Future<bool> duplicateSeason(
    String seasonId, {
    required bool keepPlayers,
    required bool keepMatches,
    required bool keepOpponents,
  }) async {
    if (seasonId.isEmpty) return false;

    try {
      final sourceRef = _firestore.collection('seasons').doc(seasonId);
      final sourceSnap = await sourceRef.get();
      if (!sourceSnap.exists) return false;

      final seasonData = sourceSnap.data();
      if (seasonData == null) return false;

      final copiedSeason = Map<String, dynamic>.from(seasonData);
      final name = copiedSeason['name'];
      if (name is String && name.trim().isNotEmpty) {
        copiedSeason['name'] = '$name (copie)';
      }

      final newSeasonRef = _firestore.collection('seasons').doc();
      final batch = _SeasonCopyBatch(_firestore);
      await batch.set(newSeasonRef, copiedSeason);

      final copiedByPath = <String, DocumentReference<Map<String, dynamic>>>{};

      if (keepPlayers) {
        await _copySeasonCollection(
          source: sourceRef.collection('players'),
          target: newSeasonRef.collection('players'),
          batch: batch,
          copiedByPath: copiedByPath,
        );
      }

      if (keepOpponents) {
        await _copySeasonCollection(
          source: sourceRef.collection('opponents'),
          target: newSeasonRef.collection('opponents'),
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
    final matches = await sourceSeasonRef.collection('matchs').get();
    for (final matchDoc in matches.docs) {
      final matchData = Map<String, dynamic>.from(matchDoc.data());
      _retargetReference(matchData, 'opponent', copiedByPath);

      final newMatchRef = newSeasonRef.collection('matchs').doc();
      await batch.set(newMatchRef, matchData);

      final goals = await matchDoc.reference.collection('goals').get();
      for (final goalDoc in goals.docs) {
        final goalData = Map<String, dynamic>.from(goalDoc.data());
        _retargetReference(goalData, 'scorer', copiedByPath);
        _retargetReference(goalData, 'passer', copiedByPath);
        await batch.set(newMatchRef.collection('goals').doc(), goalData);
      }

      final substitutes = await matchDoc.reference.collection('substitutes').get();
      for (final substituteDoc in substitutes.docs) {
        final substituteData = Map<String, dynamic>.from(substituteDoc.data());
        _retargetReference(substituteData, 'playerIn', copiedByPath);
        _retargetReference(substituteData, 'playerOut', copiedByPath);
        await batch.set(newMatchRef.collection('substitutes').doc(), substituteData);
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

  Future<void> set(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> data) async {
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
