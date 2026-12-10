import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/pages/calendar/components/calendar_list_item.dart";

void main() {
  Future<void> show(
    WidgetTester tester,
    MatchStatusEnum status, {
    int elapsedSeconds = 125,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: CalendarListItem(
          scoreTeamLeft: 1,
          scoreTeamRight: 0,
          nameTeamLeft: "Nous",
          nameTeamRight: "Eux",
          status: status,
          elapsedSeconds: elapsedSeconds,
        ),
      ),
    );
  }

  testWidgets("a running match shows a red timer and a filled circle",
      (tester) async {
    await show(tester, MatchStatusEnum.playingFirst);
    expect(find.text("2:05"), findsOneWidget);
    expect(find.byIcon(Icons.circle), findsOneWidget);
    final text = tester.widget<Text>(find.text("2:05"));
    expect(text.style?.color, Colors.red);
  });

  testWidgets("a timeout shows a red timer and a pause icon", (tester) async {
    await show(tester, MatchStatusEnum.pausedSecond);
    expect(find.text("2:05"), findsOneWidget);
    expect(find.byIcon(Icons.pause), findsOneWidget);
    final text = tester.widget<Text>(find.text("2:05"));
    expect(text.style?.color, Colors.red);
  });

  testWidgets("half time says Mi-temps in red", (tester) async {
    await show(tester, MatchStatusEnum.halfTime);
    expect(find.text("Mi-temps"), findsOneWidget);
    final text = tester.widget<Text>(find.text("Mi-temps"));
    expect(text.style?.color, Colors.red);
    expect(find.text("2:05"), findsNothing);
    expect(find.byIcon(Icons.circle), findsNothing);
    expect(find.byIcon(Icons.pause), findsNothing);
  });

  testWidgets("a finished match says so in black", (tester) async {
    await show(tester, MatchStatusEnum.finished);
    expect(find.text("Match terminé"), findsOneWidget);
    final text = tester.widget<Text>(find.text("Match terminé"));
    expect(text.style?.color, Colors.black);
    expect(find.byIcon(Icons.circle), findsNothing);
    expect(find.byIcon(Icons.pause), findsNothing);
  });
}
