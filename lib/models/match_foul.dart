import "package:flamingo/flamingo.dart";
import "package:flamingo_annotation/flamingo_annotation.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/models/extensions/match_foul_extension.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/models/player_event.dart";

part "match_foul.flamingo.dart";

class MatchFoul extends PlayerEvent<MatchFoul> {
  MatchFoul({
    super.id,
    super.snapshot,
    super.values,
    super.collectionRef,
    super.ref,
  });

  @Field()
  int? time;

  @Field()
  DocumentReference? player;
  final playerProvider = StateProvider<Player?>((_) => null);
  final _absentProvider = StateProvider<Player?>((_) => null);

  @override
  int? getTime() => time;

  @override
  DocumentReference<Object?>? getPlayer1() => player;

  @override
  StateProvider<Player?> getPlayer1Provider() => playerProvider;

  @override
  DocumentReference<Object?>? getPlayer2() => null;

  @override
  StateProvider<Player?> getPlayer2Provider() => _absentProvider;

  @override
  Widget? getIcon() => const Icon(Icons.sports, color: Colors.deepOrange);

  @override
  Widget getTitle(WidgetRef ref) {
    final named = getPlayer(ref);
    final style = Theme.of(ref.context).textTheme.bodyMedium;
    if (named == null) return Text("Faute", style: style);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: "Faute de ", style: style),
          TextSpan(
            text: named.getName(defaultValue: "-"),
            style: style?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  @override
  Widget getSubtitle(WidgetRef ref) => const SizedBox.shrink();

  @override
  Map<String, dynamic> toData() => _$toData(this);

  @override
  void fromData(Map<String, dynamic> data) => _$fromData(this, data);
}
