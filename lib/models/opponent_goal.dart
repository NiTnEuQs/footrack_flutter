import "package:flamingo/flamingo.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/models/player_event.dart";

/// One opponent goal. The match score stays on [Match.scoreOpponent]; this
/// document carries the minute so the history can show, edit and undo it.
class OpponentGoal extends PlayerEvent<OpponentGoal> {
  OpponentGoal({
    super.id,
    super.snapshot,
    super.values,
    super.collectionRef,
    super.ref,
  });

  int? time;
  final _absentProvider = StateProvider<Player?>((_) => null);

  @override
  void fromData(Map<String, dynamic> data) {
    final raw = data["time"];
    if (raw is int) {
      time = raw;
    } else if (raw is num) {
      time = raw.toInt();
    }
  }

  @override
  Map<String, dynamic> toData() {
    return <String, dynamic>{
      if (time != null) "time": time,
    };
  }

  @override
  int? getTime() => time;

  @override
  DocumentReference<Object?>? getPlayer1() => null;

  @override
  StateProvider<Player?> getPlayer1Provider() => _absentProvider;

  @override
  DocumentReference<Object?>? getPlayer2() => null;

  @override
  StateProvider<Player?> getPlayer2Provider() => _absentProvider;

  @override
  Widget? getIcon() => const Icon(Icons.sports_soccer, color: Colors.red);

  @override
  Widget getTitle(WidgetRef ref) {
    return Text(
      "But adverse",
      style: Theme.of(ref.context).textTheme.bodyMedium,
    );
  }

  @override
  Widget getSubtitle(WidgetRef ref) => const SizedBox.shrink();
}
