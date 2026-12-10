import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/extensions/object_extensions.dart";
import "package:footrack_front/models/match_card.dart";
import "package:footrack_front/models/player.dart";

extension MatchCardExtension on MatchCard? {
  Player? getPlayer(WidgetRef ref) =>
      this?.playerProvider.let((it) => ref.watch(it));

  int? getTime() => this?.time;
}
