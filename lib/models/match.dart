import "package:flamingo/flamingo.dart";
import "package:flamingo_annotation/flamingo_annotation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/extensions/object_extensions.dart";
import "package:footrack_front/extensions/snapshot_extensions.dart";
import "package:footrack_front/models/goal.dart";
import "package:footrack_front/models/match_card.dart";
import "package:footrack_front/models/match_foul.dart";
import "package:footrack_front/models/opponent.dart";
import "package:footrack_front/models/opponent_goal.dart";
import "package:footrack_front/models/squad_player.dart";
import "package:footrack_front/models/substitute.dart";

part "match.flamingo.dart";

class Match extends Document<Match> {
  Match({
    super.id,
    super.snapshot,
    super.values,
    super.collectionRef,
    Ref? ref,
  }) {
    goals = Collection(this, MatchKey.goals.value);
    substitutes = Collection(this, MatchKey.substitutes.value);
    squad = Collection(this, MatchKey.squad.value);
    cards = Collection(this, MatchKey.cards.value);
    fouls = Collection(this, MatchKey.fouls.value);

    // snapshot is a public field, so a null check on it does not promote.
    final documentSnapshot = snapshot;
    final Map<String, dynamic>? data =
        documentSnapshot != null && documentSnapshot.exists
            ? documentSnapshot.data()
            : values;
    _loadClockFields(data);

    init(ref);
  }

  /// When a half is running, this is the moment that segment started.
  /// Elapsed time is [time] plus the time since this instant. Cleared on pause and stop.
  DateTime? clockAnchor;

  /// Minute the second half starts, when the document stores `halfTime`.
  int? halfTime;

  /// Seconds played when the half-time whistle blew.
  /// Kept after the second half jumps the clock to 25:00 or 45:00,
  /// so the history can still show that minute. Not the `halfTime` field.
  int? halfBreakSeconds;

  /// Formation id such as `4-4-2` or `1-2-1`. The pitch format lives on the season.
  String? formation;

  /// [PitchOrientation.name]. Missing values stay on the vertical view.
  String? pitchOrientation;

  /// True when the match screen hides the date and team names.
  bool compactPitch = false;

  void _loadClockFields(Map<String, dynamic>? data) {
    final rawAnchor = data?["clockAnchor"];
    if (rawAnchor is Timestamp) {
      clockAnchor = rawAnchor.toDate();
    }
    final rawHalf = data?["halfTime"];
    if (rawHalf is int) {
      halfTime = rawHalf;
    }
    final rawBreak = data?["halfBreakSeconds"];
    if (rawBreak is int) {
      halfBreakSeconds = rawBreak;
    }
    final rawFormation = data?["formation"];
    if (rawFormation is String && rawFormation.isNotEmpty) {
      formation = rawFormation;
    }
    final rawOrientation = data?["pitchOrientation"];
    if (rawOrientation is String && rawOrientation.isNotEmpty) {
      pitchOrientation = rawOrientation;
    }
    compactPitch = data?["compactPitch"] == true;
  }

  void init(Ref? ref) {
    firestoreInstance.collection(goals.ref.path).snapshots().listen((snap) {
      ref?.read(goalsProvider.notifier).state =
          snap.map((e) => Goal(snapshot: e, ref: ref));
    });

    firestoreInstance
        .collection(substitutes.ref.path)
        .snapshots()
        .listen((snap) {
      ref?.read(substitutesProvider.notifier).state =
          snap.map((e) => Substitute(snapshot: e, ref: ref));
    });

    firestoreInstance.collection(squad.ref.path).snapshots().listen((snap) {
      ref?.read(squadProvider.notifier).state =
          snap.map((e) => SquadPlayer(snapshot: e, ref: ref));
    });

    firestoreInstance.collection(cards.ref.path).snapshots().listen((snap) {
      ref?.read(cardsProvider.notifier).state =
          snap.map((e) => MatchCard(snapshot: e, ref: ref));
    });

    firestoreInstance.collection(fouls.ref.path).snapshots().listen((snap) {
      ref?.read(foulsProvider.notifier).state =
          snap.map((e) => MatchFoul(snapshot: e, ref: ref));
    });

    firestoreInstance
        .collection("$documentPath/opponentGoals")
        .snapshots()
        .listen((snap) {
      ref?.read(opponentGoalsProvider.notifier).state =
          snap.docs.map((e) => OpponentGoal(snapshot: e, ref: ref)).toList();
    });

    opponent?.path.let((path) {
      firestoreInstance.doc(path).snapshots().listen((snap) {
        ref?.read(opponentProvider.notifier).state = Opponent(snapshot: snap);
      });
    });
  }

  @Field()
  String? type;

  @Field()
  Timestamp? date;

  @Field()
  String? status;

  @Field()
  int? time;

  @Field()
  int? scoreOpponent;

  // Opponent

  @Field()
  DocumentReference? opponent;
  final opponentProvider = StateProvider<Opponent?>((_) => null);

  // Goals

  @SubCollection()
  late Collection<Goal> goals;
  final goalsProvider = StateProvider<List<Goal>>((_) => []);

  // Substitutes

  @SubCollection()
  late Collection<Substitute> substitutes;
  final substitutesProvider = StateProvider<List<Substitute>>((_) => []);

  // Squad

  @SubCollection()
  late Collection<SquadPlayer> squad;
  final squadProvider = StateProvider<List<SquadPlayer>>((_) => []);

  @SubCollection()
  late Collection<MatchCard> cards;
  final cardsProvider = StateProvider<List<MatchCard>>((_) => []);

  @SubCollection()
  late Collection<MatchFoul> fouls;
  final foulsProvider = StateProvider<List<MatchFoul>>((_) => []);

  final opponentGoalsProvider = StateProvider<List<OpponentGoal>>((_) => []);

  // Json

  @override
  Map<String, dynamic> toData() => _$toData(this);

  @override
  void fromData(Map<String, dynamic> data) => _$fromData(this, data);
}
