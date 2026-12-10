import "package:flutter_test/flutter_test.dart";
import "package:footrack_front/pages/match/domain/playing_time.dart";
import "package:footrack_front/pages/stats/domain/season_stats.dart";

void main() {
  test("a starter who stays on plays the whole match", () {
    final minutes = playingMinutes(
      matchMinutes: 50,
      starters: {"a"},
      events: const [],
    );
    expect(minutes["a"], 50);
  });

  test("a substitution splits the minutes", () {
    final presence = presenceFromFacts(
      endSlots: const {"b": 0},
      substitutions: const [
        SubstitutionFact(playerInId: "b", playerOutId: "a", minute: 20),
      ],
      absences: const [],
    );
    expect(presence.starters, {"a"});
    final minutes = playingMinutes(
      matchMinutes: 50,
      starters: presence.starters,
      events: presence.events,
    );
    expect(minutes["a"], 20);
    expect(minutes["b"], 30);
    expect(minutes.containsKey("c"), isFalse);
  });

  test("a send-off stops the clock and an exclusion removes two minutes", () {
    final sentOff = presenceFromFacts(
      endSlots: const {},
      substitutions: const [],
      absences: const [
        AbsenceFact(playerId: "a", minute: 30, sentOff: true, sinBin: false),
      ],
    );
    expect(
      playingMinutes(
        matchMinutes: 50,
        starters: sentOff.starters,
        events: sentOff.events,
      )["a"],
      30,
    );

    final excluded = presenceFromFacts(
      endSlots: const {"a": 0},
      substitutions: const [],
      absences: const [
        AbsenceFact(playerId: "a", minute: 10, sentOff: false, sinBin: true),
      ],
    );
    expect(
      playingMinutes(
        matchMinutes: 50,
        starters: excluded.starters,
        events: excluded.events,
      )["a"],
      48,
    );
  });

  test("a send-off during an exclusion cancels the return", () {
    final presence = presenceFromFacts(
      endSlots: const {},
      substitutions: const [],
      absences: const [
        AbsenceFact(playerId: "a", minute: 10, sentOff: false, sinBin: true),
        AbsenceFact(playerId: "a", minute: 11, sentOff: true, sinBin: false),
      ],
    );
    expect(
      playingMinutes(
        matchMinutes: 50,
        starters: presence.starters,
        events: presence.events,
      )["a"],
      10,
    );
  });

  test("rankings, rates and chart order", () {
    final ranking = rankTotals(
      const {"a": 2, "b": 5, "c": 0, "d": 5},
      const {"a": "Ali", "b": "Zoe", "d": "Ben"},
    );
    expect(ranking.map((row) => row.id).toList(), ["d", "b", "a"]);
    expect(ranking.first.name, "Ben");

    expect(perMatch(8, 4), 2);
    expect(perMatch(3, 0), 0);

    final plots = plotsInOrder([
      MatchPlot(date: DateTime(2026, 3, 2), label: "02/03", value: 1),
      MatchPlot(date: DateTime(2026, 1, 4), label: "04/01", value: 3),
    ]);
    expect(plots.map((plot) => plot.label).toList(), ["04/01", "02/03"]);

    const first = PlayerTotals(goals: 1, assists: 0, fouls: 2, yellowCards: 1);
    const second = PlayerTotals(
      goals: 2,
      playingMinutes: 40,
      fouls: 1,
      redCards: 1,
    );
    final sum = first + second;
    expect(sum.goals, 3);
    expect(sum.fouls, 3);
    expect(sum.yellowCards, 1);
    expect(sum.redCards, 1);
    expect(sum.cards, 2);
    expect(sum.playingMinutes, 40);
    expect(chartTickLabel(3), "3");
    expect(chartTickLabel(1.6), "2");
    expect(chartAxisMax(3), 4);
    expect(chartTickStep(12), 2);
  });
}
