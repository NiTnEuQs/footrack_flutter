import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:footrack_front/components/match_elapsed_clock.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/utils/match_clock.dart";

void main() {
  test("elapsed time advances while a half is playing", () {
    final start = DateTime(2026, 6, 1, 12);
    final clock = const MatchClock().sync(
      status: MatchStatusEnum.playingFirst,
      stored: Duration.zero,
      now: start,
    );

    expect(clock.elapsedAt(start), Duration.zero);
    expect(
      clock.elapsedAt(start.add(const Duration(seconds: 5))),
      const Duration(seconds: 5),
    );
  });

  test("a rebuild with the same running status does not restart the clock", () {
    final start = DateTime(2026, 6, 1, 12);
    final later = start.add(const Duration(seconds: 10));
    final clock = const MatchClock()
        .sync(
          status: MatchStatusEnum.playingFirst,
          stored: Duration.zero,
          now: start,
        )
        .sync(
          status: MatchStatusEnum.playingFirst,
          stored: Duration.zero,
          now: later,
        );

    expect(clock.elapsedAt(later), const Duration(seconds: 10));
  });

  test("pause freezes the clock and resume continues from that time", () {
    final start = DateTime(2026, 6, 1, 12);
    final played = const MatchClock().sync(
      status: MatchStatusEnum.playingFirst,
      stored: Duration.zero,
      now: start,
    );
    final atPause = start.add(const Duration(seconds: 8));
    final paused = played.sync(
      status: MatchStatusEnum.pausedFirst,
      stored: Duration.zero,
      now: atPause,
    );

    expect(paused.elapsedAt(atPause), const Duration(seconds: 8));
    expect(
      paused.elapsedAt(atPause.add(const Duration(minutes: 2))),
      const Duration(seconds: 8),
    );

    final resumedAt = atPause.add(const Duration(minutes: 2));
    final resumed = paused.sync(
      status: MatchStatusEnum.playingFirst,
      stored: paused.elapsedAt(resumedAt),
      now: resumedAt,
    );
    expect(
      resumed.elapsedAt(resumedAt.add(const Duration(seconds: 3))),
      const Duration(seconds: 11),
    );
  });

  test("a running clock reopens from the saved segment start", () {
    final started = DateTime(2026, 6, 1, 12);
    final reopened = started.add(const Duration(minutes: 3, seconds: 4));
    final clock = const MatchClock().sync(
      status: MatchStatusEnum.playingFirst,
      stored: const Duration(seconds: 20),
      now: reopened,
      segmentStartedAt: started,
    );

    expect(clock.elapsedAt(reopened), const Duration(minutes: 3, seconds: 24));

    final paused = clock.sync(
      status: MatchStatusEnum.pausedFirst,
      stored: Duration.zero,
      now: reopened,
    );
    expect(
      paused.elapsedAt(reopened.add(const Duration(minutes: 5))),
      const Duration(minutes: 3, seconds: 24),
    );
  });

  test("stop freezes the clock", () {
    final start = DateTime(2026, 6, 1, 12);
    final played = const MatchClock().sync(
      status: MatchStatusEnum.playingSecond,
      stored: const Duration(minutes: 45),
      now: start,
    );
    final stoppedAt = start.add(const Duration(seconds: 12));
    final stopped = played.sync(
      status: MatchStatusEnum.finished,
      stored: Duration.zero,
      now: stoppedAt,
    );

    expect(
        stopped.elapsedAt(stoppedAt), const Duration(minutes: 45, seconds: 12));
    expect(
      stopped.elapsedAt(stoppedAt.add(const Duration(minutes: 10))),
      const Duration(minutes: 45, seconds: 12),
    );
    expect(statusAfterHalfTimeOrStop(MatchStatusEnum.playingSecond),
        MatchStatusEnum.finished);
    expect(statusAfterStartOrPause(MatchStatusEnum.finished), isNull);
    expect(statusAfterHalfTimeOrStop(MatchStatusEnum.finished), isNull);
  });

  test("full time jumps the clock to 50 or 90 minutes", () {
    expect(
      storedSecondsForClockChange(
        current: MatchStatusEnum.playingSecond,
        next: MatchStatusEnum.finished,
        storedSeconds: 48 * 60,
        halfTimeMinutes: 25,
      ),
      50 * 60,
    );
    expect(
      storedSecondsForClockChange(
        current: MatchStatusEnum.pausedSecond,
        next: MatchStatusEnum.finished,
        storedSeconds: 70 * 60,
        halfTimeMinutes: 45,
      ),
      90 * 60,
    );

    final start = DateTime(2026, 6, 1, 12);
    final playing = const MatchClock().sync(
      status: MatchStatusEnum.playingSecond,
      stored: const Duration(minutes: 45),
      now: start,
    );
    final endedAt = start.add(const Duration(minutes: 3));
    final ended = playing.sync(
      status: MatchStatusEnum.finished,
      stored: const Duration(minutes: 50),
      now: endedAt,
      holdStored: true,
    );
    expect(formatMatchElapsed(ended.elapsedAt(endedAt)), "50:00");
    expect(
      ended.elapsedAt(endedAt.add(const Duration(minutes: 10))),
      const Duration(minutes: 50),
    );
  });

  test("start and pause follow the current half", () {
    expect(statusAfterStartOrPause(MatchStatusEnum.none),
        MatchStatusEnum.playingFirst);
    expect(statusAfterStartOrPause(MatchStatusEnum.playingFirst),
        MatchStatusEnum.pausedFirst);
    expect(statusAfterStartOrPause(MatchStatusEnum.pausedFirst),
        MatchStatusEnum.playingFirst);
    expect(statusAfterStartOrPause(MatchStatusEnum.playingSecond),
        MatchStatusEnum.pausedSecond);
    expect(statusAfterStartOrPause(MatchStatusEnum.pausedSecond),
        MatchStatusEnum.playingSecond);
    expect(statusAfterStartOrPause(MatchStatusEnum.halfTime), isNull);
    expect(statusAfterHalfTimeOrStop(MatchStatusEnum.none),
        MatchStatusEnum.halfTime);
    expect(halfTimeOrStopLabel(MatchStatusEnum.none), "Mi-temps");
    expect(halfTimeOrStopLabel(MatchStatusEnum.halfTime), "2e mi-temps");
    expect(secondHalfElapsed(45), const Duration(minutes: 45));
    expect(MatchStatusEnum.halfTime.runsClock, isFalse);
    expect(matchIsUnderway(MatchStatusEnum.halfTime), isTrue);
  });

  test("half time is a pause, then the second half starts at the nominal minute",
      () {
    expect(
      statusAfterHalfTimeOrStop(MatchStatusEnum.playingFirst),
      MatchStatusEnum.halfTime,
    );
    expect(
      statusAfterHalfTimeOrStop(MatchStatusEnum.pausedFirst),
      MatchStatusEnum.halfTime,
    );
    expect(
      statusAfterHalfTimeOrStop(MatchStatusEnum.halfTime),
      MatchStatusEnum.playingSecond,
    );
    expect(halfTimeOrStopLabel(MatchStatusEnum.playingFirst), "Mi-temps");
    expect(halfTimeOrStopLabel(MatchStatusEnum.pausedFirst), "Mi-temps");
    expect(halfTimeOrStopLabel(MatchStatusEnum.halfTime), "2e mi-temps");
    expect(
      statusAfterHalfTimeOrStop(MatchStatusEnum.playingSecond),
      MatchStatusEnum.finished,
    );
    expect(
      statusAfterHalfTimeOrStop(MatchStatusEnum.pausedSecond),
      MatchStatusEnum.finished,
    );
    expect(halfTimeOrStopLabel(MatchStatusEnum.playingSecond), "Fin du match");
    expect(halfTimeOrStopLabel(MatchStatusEnum.pausedSecond), "Fin du match");
    expect(
      storedSecondsForClockChange(
        current: MatchStatusEnum.playingFirst,
        next: MatchStatusEnum.halfTime,
        storedSeconds: 23 * 60 + 10,
        halfTimeMinutes: 45,
      ),
      23 * 60 + 10,
    );
    expect(
      storedSecondsForClockChange(
        current: MatchStatusEnum.halfTime,
        next: MatchStatusEnum.playingSecond,
        storedSeconds: 12 * 60 + 34,
        halfTimeMinutes: 25,
      ),
      25 * 60,
    );
    expect(
      storedSecondsForClockChange(
        current: MatchStatusEnum.halfTime,
        next: MatchStatusEnum.playingSecond,
        storedSeconds: 12 * 60 + 34,
        halfTimeMinutes: 45,
      ),
      45 * 60,
    );
    expect(
      storedSecondsForClockChange(
        current: MatchStatusEnum.playingFirst,
        next: MatchStatusEnum.playingSecond,
        storedSeconds: 23 * 60 + 10,
        halfTimeMinutes: 45,
      ),
      45 * 60,
    );
  });

  test("first half, break, second half, then full time", () {
    final kickoff = DateTime(2026, 6, 1, 12);
    final first = const MatchClock().sync(
      status: MatchStatusEnum.playingFirst,
      stored: Duration.zero,
      now: kickoff,
    );
    final whistle = kickoff.add(const Duration(minutes: 12, seconds: 34));
    final breakClock = first.sync(
      status: MatchStatusEnum.halfTime,
      stored: Duration.zero,
      now: whistle,
    );

    expect(breakClock.isRunning, isFalse);
    expect(
      breakClock.elapsedAt(whistle),
      const Duration(minutes: 12, seconds: 34),
    );
    expect(
      breakClock.elapsedAt(whistle.add(const Duration(minutes: 8))),
      const Duration(minutes: 12, seconds: 34),
    );

    final restart = whistle.add(const Duration(minutes: 8));
    final second = breakClock.sync(
      status: MatchStatusEnum.playingSecond,
      stored: const Duration(minutes: 25),
      now: restart,
    );
    expect(second.elapsedAt(restart), const Duration(minutes: 25));
    expect(formatMatchElapsed(second.elapsedAt(restart)), "25:00");
    expect(
      second.elapsedAt(restart.add(const Duration(seconds: 5))),
      const Duration(minutes: 25, seconds: 5),
    );

    final endedAt = restart.add(const Duration(minutes: 3));
    final ended = second.sync(
      status: MatchStatusEnum.finished,
      stored: Duration.zero,
      now: endedAt,
    );
    expect(ended.elapsedAt(endedAt), const Duration(minutes: 28));
    expect(
      ended.elapsedAt(endedAt.add(const Duration(minutes: 10))),
      const Duration(minutes: 28),
    );
  });

  test("half time jumps the stored total before the next tick", () {
    final start = DateTime(2026, 6, 1, 12);
    final first = const MatchClock().sync(
      status: MatchStatusEnum.playingFirst,
      stored: const Duration(minutes: 12, seconds: 34),
      now: start,
    );
    final atHalf = start.add(const Duration(seconds: 20));
    final second = first.sync(
      status: MatchStatusEnum.playingSecond,
      stored: const Duration(minutes: 25),
      now: atHalf,
    );

    expect(second.elapsedAt(atHalf), const Duration(minutes: 25));
    expect(
      formatMatchElapsed(second.elapsedAt(atHalf)),
      "25:00",
    );

    final grass = second.sync(
      status: MatchStatusEnum.playingSecond,
      stored: const Duration(minutes: 45),
      now: atHalf,
    );
    expect(formatMatchElapsed(grass.elapsedAt(atHalf)), "45:00");
  });

  testWidgets("half time freezes the clock, then the second half shows 25:00",
      (tester) async {
    var now = DateTime(2026, 6, 1, 12);
    final controller = MatchClockController(now: () => now);
    addTearDown(controller.dispose);

    Future<void> show(MatchStatusEnum status, int seconds) {
      return tester.pumpWidget(
        MaterialApp(
          home: MatchElapsedClock(
            controller: controller,
            status: status,
            baseSeconds: seconds,
            segmentStartedAt: now,
          ),
        ),
      );
    }

    await show(MatchStatusEnum.playingFirst, 12 * 60 + 34);
    expect(find.text("12:34"), findsOneWidget);
    expect(
      tester.widget<Text>(find.text("12:34")).style?.color,
      Colors.red,
    );

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("12:35"), findsOneWidget);

    await show(MatchStatusEnum.halfTime, 12 * 60 + 35);
    expect(find.text("12:35"), findsOneWidget);
    expect(
      tester.widget<Text>(find.text("12:35")).style?.color,
      isNot(Colors.red),
    );

    now = now.add(const Duration(minutes: 6));
    await tester.pump(const Duration(minutes: 6));
    expect(find.text("12:35"), findsOneWidget);

    await show(MatchStatusEnum.playingSecond, 25 * 60);
    expect(find.text("25:00"), findsOneWidget);
    expect(
      tester.widget<Text>(find.text("25:00")).style?.color,
      Colors.red,
    );

    await show(MatchStatusEnum.playingSecond, 45 * 60);
    expect(find.text("45:00"), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets("clock text ticks, then holds on pause and stop", (tester) async {
    var now = DateTime(2026, 6, 1, 12);
    final controller = MatchClockController(now: () => now);
    addTearDown(controller.dispose);

    Future<void> show(MatchStatusEnum status, int baseSeconds) {
      return tester.pumpWidget(
        MaterialApp(
          home: MatchElapsedClock(
            controller: controller,
            status: status,
            baseSeconds: baseSeconds,
          ),
        ),
      );
    }

    await show(MatchStatusEnum.playingFirst, 0);
    expect(find.text("0:00"), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("0:01"), findsOneWidget);

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("0:02"), findsOneWidget);

    await show(MatchStatusEnum.pausedFirst, 2);
    expect(find.text("0:02"), findsOneWidget);

    now = now.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text("0:02"), findsOneWidget);

    await show(MatchStatusEnum.finished, 2);
    expect(find.text("0:02"), findsOneWidget);

    now = now.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text("0:02"), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets("reopening a running clock shows the saved elapsed time",
      (tester) async {
    final started = DateTime(2026, 6, 1, 12);
    final now = started.add(const Duration(seconds: 9));
    final controller = MatchClockController(now: () => now);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: MatchElapsedClock(
          controller: controller,
          status: MatchStatusEnum.playingFirst,
          baseSeconds: 15,
          segmentStartedAt: started,
        ),
      ),
    );

    expect(find.text("0:24"), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets("a tick rebuilds the clock and not its parent", (tester) async {
    var now = DateTime(2026, 6, 1, 12);
    final controller = MatchClockController(now: () => now);
    addTearDown(controller.dispose);
    var parentBuilds = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            parentBuilds++;
            return MatchElapsedClock(
              controller: controller,
              status: MatchStatusEnum.playingFirst,
              baseSeconds: 0,
            );
          },
        ),
      ),
    );
    expect(find.text("0:00"), findsOneWidget);
    final buildsAfterMount = parentBuilds;

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text("0:01"), findsOneWidget);
    expect(parentBuilds, buildsAfterMount);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
