import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/extensions/object_extensions.dart";
import "package:footrack_front/models/match_foul.dart";
import "package:footrack_front/models/player.dart";

extension MatchFoulExtension on MatchFoul? {
  Player? getPlayer(WidgetRef ref) =>
      this?.playerProvider.let((it) => ref.watch(it));

  int? getTime() => this?.time;
}
