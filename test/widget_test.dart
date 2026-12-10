import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/ui/pitch_board.dart";

void main() {
  testWidgets("a tap on a pitch player selects that player", (tester) async {
    String? tapped;
    final formation = formationFor(PitchFormat.futsal, "1-2-1");

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 480,
            child: PitchBoard(
              slots: slotsOf(formation),
              playersBySlot: const {
                1: PitchPlayer(id: "ali", name: "Hugo", goalkeeper: false),
              },
              onTapPlayer: (id) => tapped = id,
              onDropOnPlayer: (_, __) {},
              onDropOnSlot: (_, __) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text("GB"), findsOneWidget);
    expect(find.text("Hugo"), findsOneWidget);

    await tester.tap(find.text("Hugo"));
    await tester.pump();

    expect(tapped, "ali");
  });
}
