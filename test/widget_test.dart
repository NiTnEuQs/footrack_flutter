import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/ui/pitch_board.dart";
import "package:footrack_front/pages/match/ui/player_action_dialog.dart";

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
    expect(find.byIcon(Icons.person), findsOneWidget);
  });

  testWidgets("cards, goals and assists are visible beside the player",
      (tester) async {
    final formation = formationFor(PitchFormat.grass, "4-4-2");

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 480,
            child: PitchBoard(
              slots: slotsOf(formation),
              playersBySlot: const {
                2: PitchPlayer(
                  id: "ali",
                  name: "Hugo",
                  goalkeeper: false,
                  cards: [CardColor.yellow, CardColor.red],
                  goals: 2,
                  assists: 1,
                ),
              },
              onTapPlayer: (_) {},
              onDropOnPlayer: (_, __) {},
              onDropOnSlot: (_, __) {},
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey("card-0-yellow")), findsOneWidget);
    expect(find.byKey(const ValueKey("card-1-red")), findsOneWidget);
    expect(find.byKey(const ValueKey("goals-2")), findsOneWidget);
    expect(find.byKey(const ValueKey("assists-1")), findsOneWidget);
    expect(find.text("2"), findsOneWidget);
    expect(find.text("1"), findsOneWidget);
    expect(find.byKey(const ValueKey("fouls-2")), findsNothing);
  });

  testWidgets("a sending-off blocks the empty slot", (tester) async {
    String? dropped;
    final formation = formationFor(PitchFormat.futsal, "1-2-1");

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 480,
            child: PitchBoard(
              slots: slotsOf(formation),
              blockedSlots: const {1},
              playersBySlot: const {
                2: PitchPlayer(id: "ali", name: "Hugo", goalkeeper: false),
              },
              onTapPlayer: (_) {},
              onDropOnPlayer: (_, __) {},
              onDropOnSlot: (_, slot) => dropped = "$slot",
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.block), findsOneWidget);
    expect(find.byKey(const ValueKey("blocked-slot")), findsOneWidget);

    final gesture = await tester.startGesture(tester.getCenter(find.text("Hugo")));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byIcon(Icons.block)));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(dropped, isNull);
  });

  testWidgets("the player dialog records a goal, a card or a foul in one tap",
      (tester) async {
    PlayerAction? chosen;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () async {
                  chosen = await showPlayerActions(
                    context,
                    name: "Hugo",
                    photoUrl: null,
                    format: PitchFormat.futsal,
                    goals: 2,
                    assists: 1,
                    blueCards: 1,
                  );
                },
                child: const Text("open"),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();

    expect(find.text("Hugo"), findsOneWidget);
    expect(find.text("2 buts · 1 passe · 0 faute"), findsOneWidget);
    expect(find.text("1 bleu · 0 jaune · 0 rouge"), findsOneWidget);
    expect(find.text("Bleu"), findsOneWidget);
    expect(find.bySemanticsLabel("Photo manquante"), findsOneWidget);

    await tester.tap(find.text("But"));
    await tester.pumpAndSettle();
    expect(chosen, isA<GoalAction>());

    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Jaune"));
    await tester.pumpAndSettle();
    expect(chosen, isA<CardAction>());
    expect((chosen! as CardAction).color, CardColor.yellow);

    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();
    expect(find.text("Retirer de la feuille"), findsNothing);
    await tester.tap(find.text("Faute"));
    await tester.pumpAndSettle();
    expect(chosen, isA<FoulAction>());
  });

  testWidgets("a bench player can be removed from the match sheet",
      (tester) async {
    PlayerAction? chosen;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () async {
                  chosen = await showPlayerActions(
                    context,
                    name: "Hugo",
                    photoUrl: null,
                    format: PitchFormat.grass,
                    allowRemove: true,
                  );
                },
                child: const Text("open"),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();

    expect(find.text("Jaune"), findsOneWidget);
    expect(find.text("Rouge"), findsOneWidget);
    expect(find.text("Retirer de la feuille"), findsOneWidget);

    await tester.tap(find.text("Retirer de la feuille"));
    await tester.pumpAndSettle();
    expect(chosen, isA<RemoveFromSheetAction>());
  });
}
