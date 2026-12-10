import "package:flamingo/flamingo.dart";
import "package:flamingo_annotation/flamingo_annotation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/extensions/object_extensions.dart";
import "package:footrack_front/models/player.dart";

part "squad_player.flamingo.dart";

class SquadPlayer extends Document<SquadPlayer> {
  SquadPlayer({
    super.id,
    super.snapshot,
    super.values,
    super.collectionRef,
    Ref? ref,
  }) {
    _loadSlot();
    init(ref);
  }

  /// Pitch slot index while the player is on the field. Null means the bench.
  int? slot;

  /// Match elapsed seconds when the player last sat down. Null means the
  /// bench stint started at kickoff, or they are on the pitch.
  int? benchSince;

  void _loadSlot() {
    final documentSnapshot = snapshot;
    final Map<String, dynamic>? data =
        documentSnapshot != null && documentSnapshot.exists
            ? documentSnapshot.data()
            : values;
    final raw = data?["slot"];
    if (raw is int) {
      slot = raw;
    } else if (raw is num) {
      slot = raw.toInt();
    }
    final rawSince = data?["benchSince"];
    if (rawSince is int) {
      benchSince = rawSince;
    } else if (rawSince is num) {
      benchSince = rawSince.toInt();
    }
  }

  void init(Ref? ref) {
    player?.path.let((path) {
      firestoreInstance.doc(path).snapshots().listen((snap) {
        ref?.read(playerProvider.notifier).state = Player(snapshot: snap);
      });
    });
  }

  // Player

  @Field()
  DocumentReference? player;
  final playerProvider = StateProvider<Player?>((_) => null);

  // Json

  @override
  Map<String, dynamic> toData() => _$toData(this);

  @override
  void fromData(Map<String, dynamic> data) => _$fromData(this, data);
}
