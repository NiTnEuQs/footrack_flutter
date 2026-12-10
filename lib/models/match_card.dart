import "package:flamingo/flamingo.dart";
import "package:flamingo_annotation/flamingo_annotation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/extensions/object_extensions.dart";
import "package:footrack_front/models/player.dart";

part "match_card.flamingo.dart";

class MatchCard extends Document<MatchCard> {
  MatchCard({
    super.id,
    super.snapshot,
    super.values,
    super.collectionRef,
    Ref? ref,
  }) {
    _loadExtras();
    init(ref);
  }

  /// `blue`, `yellow` or `red`.
  String? color;

  /// True when this card sent the player off (red, or the second yellow).
  bool sentOff = false;

  /// Pitch slot to restore if this card is undone. Null when they were benched.
  int? slotBefore;

  void _loadExtras() {
    final documentSnapshot = snapshot;
    final Map<String, dynamic>? data =
        documentSnapshot != null && documentSnapshot.exists
            ? documentSnapshot.data()
            : values;
    final rawColor = data?["color"];
    if (rawColor is String && rawColor.isNotEmpty) color = rawColor;
    sentOff = data?["sentOff"] == true;
    final rawSlot = data?["slotBefore"];
    if (rawSlot is int) {
      slotBefore = rawSlot;
    } else if (rawSlot is num) {
      slotBefore = rawSlot.toInt();
    }
  }

  void init(Ref? ref) {
    player?.path.let((path) {
      firestoreInstance.doc(path).snapshots().listen((snap) {
        ref?.read(playerProvider.notifier).state = Player(snapshot: snap);
      });
    });
  }

  @Field()
  int? time;

  @Field()
  DocumentReference? player;
  final playerProvider = StateProvider<Player?>((_) => null);

  @override
  Map<String, dynamic> toData() => _$toData(this);

  @override
  void fromData(Map<String, dynamic> data) => _$fromData(this, data);
}
