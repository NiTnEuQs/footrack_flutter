import "package:flamingo/flamingo.dart";
import "package:flamingo_annotation/flamingo_annotation.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/models/extensions/match_card_extension.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/models/player_event.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";

part "match_card.flamingo.dart";

class MatchCard extends PlayerEvent<MatchCard> {
  MatchCard({
    super.id,
    super.snapshot,
    super.values,
    super.collectionRef,
    super.ref,
  }) {
    _loadExtras();
  }

  /// `blue`, `yellow` or `red`.
  String? color;

  /// True when this card sent the player off (red, or the second yellow).
  bool sentOff = false;

  /// Pitch slot to restore if this card is undone. Null when they were benched.
  int? slotBefore;

  /// Futsal first yellow: two match minutes off the pitch.
  bool sinBin = false;

  /// Match elapsed seconds when the exclusion started.
  int? sinBinStartedAtSeconds;

  /// The two minutes have elapsed, or the exclusion was superseded.
  bool sinBinServed = false;

  void _loadExtras() {
    final documentSnapshot = snapshot;
    final Map<String, dynamic>? data =
        documentSnapshot != null && documentSnapshot.exists
            ? documentSnapshot.data()
            : values;
    final rawColor = data?["color"];
    if (rawColor is String && rawColor.isNotEmpty) color = rawColor;
    sentOff = data?["sentOff"] == true;
    sinBin = data?["sinBin"] == true;
    sinBinServed = data?["sinBinServed"] == true;
    final rawStarted = data?["sinBinStartedAt"];
    if (rawStarted is int) {
      sinBinStartedAtSeconds = rawStarted;
    } else if (rawStarted is num) {
      sinBinStartedAtSeconds = rawStarted.toInt();
    }
    final rawSlot = data?["slotBefore"];
    if (rawSlot is int) {
      slotBefore = rawSlot;
    } else if (rawSlot is num) {
      slotBefore = rawSlot.toInt();
    }
  }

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
  Widget? getIcon() {
    return Icon(
      Icons.square,
      color: _cardIconColor(cardColorFromStorage(color)),
    );
  }

  @override
  Widget getTitle(WidgetRef ref) {
    final named = getPlayer(ref);
    final style = Theme.of(ref.context).textTheme.bodyMedium;
    final title = cardColorFromStorage(color)?.historyTitle ?? "Carton";
    if (named == null) return Text(title, style: style);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: "$title de ", style: style),
          TextSpan(
            text: named.getName(defaultValue: "-"),
            style: style?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  @override
  Widget getSubtitle(WidgetRef ref) {
    final style = Theme.of(ref.context).textTheme.labelMedium;
    if (sentOff) return Text("Expulsion", style: style);
    if (sinBin) return Text("Exclusion 2 min", style: style);
    return const SizedBox.shrink();
  }

  @override
  Map<String, dynamic> toData() => _$toData(this);

  @override
  void fromData(Map<String, dynamic> data) => _$fromData(this, data);
}

Color _cardIconColor(CardColor? color) {
  switch (color) {
    case CardColor.blue:
      return const Color(0xFF1565C0);
    case CardColor.yellow:
      return const Color(0xFFF9A825);
    case CardColor.red:
      return const Color(0xFFC62828);
    case null:
      return const Color(0xFF616161);
  }
}
