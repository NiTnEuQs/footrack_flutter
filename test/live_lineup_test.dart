import "package:flutter_test/flutter_test.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/live_history.dart";
import "package:footrack_front/pages/match/domain/live_lineup.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/domain/pitch_orientation.dart";

void main() {
  test("default formations field the right number of players", () {
    expect(formationFor(PitchFormat.futsal, null).id, "1-2-1");
    expect(formationFor(PitchFormat.grass, null).id, "4-4-2");
    expect(formationFor(PitchFormat.grass, "missing").id, "4-4-2");

    for (final formation in formationsFor(PitchFormat.futsal)) {
      expect(formation.playersOnField, 5);
      expect(slotsOf(formation), hasLength(5));
    }
    for (final formation in formationsFor(PitchFormat.grass)) {
      expect(formation.playersOnField, 11);
      expect(slotsOf(formation), hasLength(11));
    }
  });

  test("the goalkeeper is the bottom slot and lines keep their counts", () {
    final slots = slotsOf(formationFor(PitchFormat.grass, "4-3-3"));
    expect(slots.first.goalkeeper, isTrue);
    expect(slots.first.index, 0);
    expect(slots.first.x, 0.5);
    for (final slot in slots.skip(1)) {
      expect(slot.y, lessThan(slots.first.y));
      expect(slot.goalkeeper, isFalse);
    }

    final futsal = slotsOf(formationFor(PitchFormat.futsal, "2-2"));
    expect(futsal.map((slot) => slot.index), [0, 1, 2, 3, 4]);
  });

  test("an unknown season format stays on grass", () {
    expect(pitchFormatFromStorage(null), PitchFormat.grass);
    expect(pitchFormatFromStorage("futsal"), PitchFormat.futsal);
    expect(formationFor(PitchFormat.futsal, "4-4-2").id, "1-2-1");
    expect(formationsFor(PitchFormat.grass).map((item) => item.id), [
      "4-4-2",
      "4-3-3",
      "4-2-3-1",
      "3-5-2",
    ]);
  });

  test(
      "normalize drops out-of-range slots and a second player on the same mark",
      () {
    final slots = normalizeSlots(
      {"gk": 0, "extra": 8, "a": 1, "b": 1},
      PitchFormat.futsal.playersOnField,
    );

    expect(slots, {"gk": 0, "a": 1});
  });

  test("dropping a substitute on a starter is a substitution at that slot", () {
    const before = {"starter": 3};
    final plan = planDropOnPlayer(
      slots: before,
      draggedId: "sub",
      targetId: "starter",
    );

    expect(plan, isA<SubstitutionDrop>());
    final substitution = (plan as SubstitutionDrop).substitution;
    expect(substitution.playerInId, "sub");
    expect(substitution.playerOutId, "starter");
    expect(substitution.slotIndex, 3);
    expect(substitution.slots, {"sub": 3});
    expect(before, {"starter": 3});
  });

  test("dropping a starter on a bench player brings that player on", () {
    final plan = planDropOnPlayer(
      slots: {"starter": 2, "other": 4},
      draggedId: "starter",
      targetId: "bench",
    );

    final substitution = (plan as SubstitutionDrop).substitution;
    expect(substitution.playerInId, "bench");
    expect(substitution.playerOutId, "starter");
    expect(substitution.slots, {"other": 4, "bench": 2});
  });

  test("two starters swap spots without a substitution", () {
    final plan = planDropOnPlayer(
      slots: {"left": 1, "right": 2},
      draggedId: "left",
      targetId: "right",
    );

    final placement = (plan as PlacementDrop).placement;
    expect(placement.slots, {"left": 2, "right": 1});
    expect(placement.moves, hasLength(2));
    expect(
      undoMoves(placement.slots, placement.moves),
      {"left": 1, "right": 2},
    );
  });

  test("an empty slot places the player and the bench sends them off", () {
    final placed = planDropOnSlot(
      slots: {"gk": 0},
      draggedId: "winger",
      slotIndex: 4,
      fieldSize: 5,
    );
    final onPitch = (placed as PlacementDrop).placement;
    expect(onPitch.slots, {"gk": 0, "winger": 4});

    final benched = planDropOnBench(slots: onPitch.slots, draggedId: "winger");
    expect((benched as PlacementDrop).placement.slots, {"gk": 0});
    expect(
      undoMoves(onPitch.slots, onPitch.moves),
      {"gk": 0},
    );
  });

  test("dropping onto an occupied slot replaces that player", () {
    final plan = planDropOnSlot(
      slots: {"starter": 1},
      draggedId: "sub",
      slotIndex: 1,
      fieldSize: 5,
    );

    final substitution = (plan as SubstitutionDrop).substitution;
    expect(substitution.playerOutId, "starter");
    expect(substitution.slots, {"sub": 1});
  });

  test("a drop on the same player or an out-of-range slot is ignored", () {
    expect(
      planDropOnPlayer(slots: {"a": 1}, draggedId: "a", targetId: "a"),
      isA<IgnoredDrop>(),
    );
    expect(
      planDropOnPlayer(slots: {}, draggedId: "a", targetId: "b"),
      isA<IgnoredDrop>(),
    );
    expect(
      planDropOnSlot(slots: {}, draggedId: "a", slotIndex: 9, fieldSize: 5),
      isA<IgnoredDrop>(),
    );
    expect(
      planDropOnBench(slots: {}, draggedId: "a"),
      isA<IgnoredDrop>(),
    );
  });

  test("undoing substitutions in reverse restores the original lineup", () {
    var slots = {"a": 1, "gk": 0};
    slots = (planDropOnPlayer(
      slots: slots,
      draggedId: "b",
      targetId: "a",
    ) as SubstitutionDrop)
        .substitution
        .slots;
    expect(slots, {"gk": 0, "b": 1});

    slots = (planDropOnPlayer(
      slots: slots,
      draggedId: "c",
      targetId: "b",
    ) as SubstitutionDrop)
        .substitution
        .slots;
    expect(slots, {"gk": 0, "c": 1});

    slots = undoSubstitution(slots, "c", "b");
    expect(slots, {"gk": 0, "b": 1});
    slots = undoSubstitution(slots, "b", "a");
    expect(slots, {"gk": 0, "a": 1});
  });

  test("undoing an old substitution leaves players who are both benched", () {
    final slots = {"c": 1};
    expect(undoSubstitution(slots, "b", "a"), {"c": 1});
  });

  test("shrinking the format benches indexes that no longer exist", () {
    final before = {"gk": 0, "back": 2, "wing": 8};
    final after = slotsAfterFormat(before, PitchFormat.futsal);
    expect(after, {"gk": 0, "back": 2});

    final moves = movesForSlotChange(before, after);
    expect(moves, hasLength(1));
    expect(moves.single.playerId, "wing");
    expect(moves.single.toSlot, isNull);
    expect(undoMoves(after, moves), before);
  });

  test("slot writes assign every squad player and clear the bench", () {
    final writes = slotWrites(
      squadIdByPlayerPath: {
        "gk": "s-gk",
        "wing": "s-wing",
        "bench": "s-bench",
      },
      nextByPlayerPath: {"gk": 0, "bench": 2},
    );

    expect(writes, {"s-gk": 0, "s-wing": null, "s-bench": 2});
  });

  test("the first minute is 1 and later minutes follow the clock", () {
    expect(eventMinute(matchStarted: false, elapsed: Duration.zero), isNull);
    expect(
      eventMinute(matchStarted: true, elapsed: const Duration(seconds: 30)),
      1,
    );
    expect(
      eventMinute(matchStarted: true, elapsed: const Duration(seconds: 90)),
      1,
    );
    expect(
      eventMinute(matchStarted: true, elapsed: const Duration(seconds: 120)),
      2,
    );
    expect(
      eventMinute(
          matchStarted: true, elapsed: const Duration(minutes: 45, seconds: 5)),
      45,
    );

    final started = DateTime(2026, 6, 1, 12);
    expect(
      liveEventMinute(
        matchStarted: false,
        storedSeconds: 0,
        segmentStartedAt: started,
        clockRunning: true,
        now: started,
      ),
      isNull,
    );
    expect(
      liveEventMinute(
        matchStarted: true,
        storedSeconds: 20,
        segmentStartedAt: started,
        clockRunning: true,
        now: started.add(const Duration(seconds: 50)),
      ),
      1,
    );
    expect(
      liveEventMinute(
        matchStarted: true,
        storedSeconds: 40 * 60,
        segmentStartedAt: null,
        clockRunning: false,
        now: started,
      ),
      40,
    );
  });

  test("goals, passes and substitutions are listed newest first and undoable",
      () {
    String name(String id) => id;

    final pending = buildLiveHistory(
      goals: [
        const StoredGoal(
          id: "g1",
          scorerId: "ali",
          passerId: null,
          passerPending: true,
          minute: 12,
          createdAtMillis: 1000,
          updatedAtMillis: 1000,
        ),
      ],
      subs: const [],
      placements: const [],
      name: name,
    );
    expect(pending, hasLength(1));
    expect(pending.single.kind, HistoryKind.goal);
    expect(pending.single.title, "But de ali");
    expect(pending.single.subtitle, "Passeur ?");

    final resolved = buildLiveHistory(
      goals: [
        const StoredGoal(
          id: "g1",
          scorerId: "ali",
          passerId: "boa",
          passerPending: false,
          minute: 12,
          createdAtMillis: 1000,
          updatedAtMillis: 1500,
        ),
      ],
      subs: [
        const StoredSub(
          id: "s1",
          playerInId: "cam",
          playerOutId: "ali",
          minute: 20,
          createdAtMillis: 2000,
        ),
      ],
      placements: [
        const StoredPlacement(
          id: "p1",
          moves: [PlayerMove(playerId: "deo", fromSlot: null, toSlot: 4)],
          sortMillis: 500,
          minute: 3,
        ),
      ],
      name: name,
    );

    expect(resolved.map((row) => row.kind), [
      HistoryKind.substitution,
      HistoryKind.passer,
      HistoryKind.goal,
      HistoryKind.placement,
    ]);
    expect(resolved[0].title, "Entrée de cam");
    expect(resolved[0].subtitle, "Sortie de ali");
    expect(resolved[0].substituteId, "s1");
    expect(resolved[1].title, "Passe de boa");
    expect(resolved[1].goalId, "g1");
    expect(resolved[3].title, "Titulaire : deo");
  });

  test("a goal saved with no passer and an own goal stay distinct", () {
    final rows = buildLiveHistory(
      goals: const [
        StoredGoal(
          id: "own",
          scorerId: null,
          passerId: null,
          passerPending: false,
          minute: 5,
          createdAtMillis: 100,
          updatedAtMillis: 100,
        ),
        StoredGoal(
          id: "g2",
          scorerId: "ali",
          passerId: null,
          passerPending: false,
          minute: 8,
          createdAtMillis: 200,
          updatedAtMillis: 200,
        ),
      ],
      subs: const [],
      placements: const [],
      name: (id) => id,
    );

    final own = rows.where((row) => row.goalId == "own").toList();
    expect(own, hasLength(1));
    expect(own.single.title, "Contre son camp");

    final scored = rows.where((row) => row.goalId == "g2").toList();
    expect(
        scored.map((row) => row.kind), [HistoryKind.passer, HistoryKind.goal]);
    expect(scored.first.title, "Pas de passeur");
  });

  test("a bench return is labelled in the history", () {
    final rows = buildLiveHistory(
      goals: const [],
      subs: const [],
      placements: const [
        StoredPlacement(
          id: "off",
          moves: [PlayerMove(playerId: "ali", fromSlot: 3, toSlot: null)],
          sortMillis: 1,
          minute: null,
        ),
      ],
      name: (id) => id,
    );

    expect(rows.single.title, "Banc : ali");
  });

  test("card colors follow the season format", () {
    expect(cardColorsFor(PitchFormat.grass), [CardColor.yellow, CardColor.red]);
    expect(
      cardColorsFor(PitchFormat.futsal),
      [CardColor.blue, CardColor.yellow, CardColor.red],
    );
    expect(cardColorFromStorage("blue"), CardColor.blue);
    expect(cardColorFromStorage(null), isNull);
  });

  test(
      "a red or a second yellow sends the player off and undo restores the slot",
      () {
    const onPitch = {"gk": 0, "ali": 3};

    final yellow = planCard(
      format: PitchFormat.grass,
      slots: onPitch,
      playerId: "ali",
      color: CardColor.yellow,
      existingColors: const [],
    );
    expect(yellow.sentOff, isFalse);
    expect(yellow.sinBin, isFalse);
    expect(yellow.slots, onPitch);

    final blue = planCard(
      format: PitchFormat.grass,
      slots: onPitch,
      playerId: "ali",
      color: CardColor.blue,
      existingColors: const [CardColor.yellow],
    );
    expect(blue.sentOff, isFalse);
    expect(blue.sinBin, isFalse);

    final secondYellow = planCard(
      format: PitchFormat.grass,
      slots: onPitch,
      playerId: "ali",
      color: CardColor.yellow,
      existingColors: const [CardColor.yellow],
    );
    expect(secondYellow.sentOff, isTrue);
    expect(secondYellow.slotBefore, 3);
    expect(secondYellow.slots, {"gk": 0});
    expect(
      lineupAfterCardUndo(
        slots: secondYellow.slots,
        playerId: "ali",
        sentOff: true,
        slotBefore: secondYellow.slotBefore,
      ),
      onPitch,
    );

    final red = planCard(
      format: PitchFormat.grass,
      slots: onPitch,
      playerId: "ali",
      color: CardColor.red,
      existingColors: const [],
    );
    expect(red.sentOff, isTrue);
    expect(red.slots.containsKey("ali"), isFalse);
  });

  test("undo of a sending-off leaves a player who took the slot", () {
    final restored = lineupAfterCardUndo(
      slots: const {"gk": 0, "sub": 3},
      playerId: "ali",
      sentOff: true,
      slotBefore: 3,
    );

    expect(restored, {"gk": 0, "sub": 3});
  });

  test("a sent-off player cannot be dropped back onto the pitch", () {
    final plan = planDropOnSlot(
      slots: const {"gk": 0},
      draggedId: "ali",
      slotIndex: 3,
      fieldSize: 5,
      lockedIds: const {"ali"},
    );
    expect(plan, isA<IgnoredDrop>());

    final ontoStarter = planDropOnPlayer(
      slots: const {"gk": 0, "starter": 2},
      draggedId: "ali",
      targetId: "starter",
      lockedIds: const {"ali"},
    );
    expect(ontoStarter, isA<IgnoredDrop>());
  });

  test("a sending-off blocks the empty slot until the card is undone", () {
    const cards = [
      StoredCard(
        id: "c1",
        playerId: "ali",
        color: CardColor.red,
        minute: 12,
        createdAtMillis: 1,
        sentOff: true,
        slotBefore: 3,
      ),
      StoredCard(
        id: "c2",
        playerId: "boa",
        color: CardColor.yellow,
        minute: 8,
        createdAtMillis: 2,
        sentOff: false,
        sinBin: true,
        slotBefore: 2,
      ),
    ];
    expect(blockedSlotIndexes(cards), {3});

    final refused = planDropOnSlot(
      slots: const {"gk": 0},
      draggedId: "cam",
      slotIndex: 3,
      fieldSize: 5,
      blockedSlots: blockedSlotIndexes(cards),
    );
    expect(refused, isA<IgnoredDrop>());

    final elsewhere = planDropOnSlot(
      slots: const {"gk": 0},
      draggedId: "cam",
      slotIndex: 2,
      fieldSize: 5,
      blockedSlots: blockedSlotIndexes(cards),
    );
    expect(elsewhere, isA<PlacementDrop>());
    final counted =
        countCards(const [CardColor.blue, CardColor.yellow, CardColor.red]);
    expect(counted.blue, 1);
    expect(counted.yellow, 1);
    expect(counted.red, 1);
  });

  test("fouls are counted per player and for the team", () {
    const fouls = [
      StoredFoul(id: "f1", playerId: "ali", minute: 4, createdAtMillis: 1),
      StoredFoul(id: "f2", playerId: "boa", minute: 5, createdAtMillis: 2),
      StoredFoul(id: "f3", playerId: "ali", minute: 9, createdAtMillis: 3),
    ];

    expect(foulsByPlayer(fouls), {"ali": 2, "boa": 1});
    expect(teamFoulCount(fouls), 3);
    expect(teamFoulCount(const []), 0);
  });

  test("cards and fouls are listed newest first and can be undone on their own",
      () {
    final rows = buildLiveHistory(
      goals: const [],
      subs: const [],
      placements: const [],
      cards: const [
        StoredCard(
          id: "c1",
          playerId: "ali",
          color: CardColor.yellow,
          minute: 12,
          createdAtMillis: 100,
          sentOff: false,
        ),
        StoredCard(
          id: "c2",
          playerId: "ali",
          color: CardColor.red,
          minute: 40,
          createdAtMillis: 300,
          sentOff: true,
          slotBefore: 4,
        ),
      ],
      fouls: const [
        StoredFoul(id: "f1", playerId: "boa", minute: 15, createdAtMillis: 200),
      ],
      name: (id) => id,
    );

    expect(rows.map((row) => row.kind), [
      HistoryKind.card,
      HistoryKind.foul,
      HistoryKind.card,
    ]);
    expect(rows[0].title, "Carton rouge");
    expect(rows[0].subtitle, "Expulsion de ali");
    expect(rows[0].cardId, "c2");
    expect(rows[1].title, "Faute de boa");
    expect(rows[1].foulId, "f1");
    expect(rows[2].title, "Carton jaune");
    expect(rows[2].subtitle, "ali");
  });

  test("futsal: first yellow excludes for two minutes, second yellow sends off",
      () {
    const onPitch = {"gk": 0, "ali": 2};

    final first = planCard(
      format: PitchFormat.futsal,
      slots: onPitch,
      playerId: "ali",
      color: CardColor.yellow,
      existingColors: const [],
    );
    expect(first.sinBin, isTrue);
    expect(first.sentOff, isFalse);
    expect(first.slotBefore, 2);
    expect(first.slots.containsKey("ali"), isFalse);
    expect(
      lineupAfterCardUndo(
        slots: first.slots,
        playerId: "ali",
        sentOff: false,
        sinBin: true,
        slotBefore: first.slotBefore,
      ),
      onPitch,
    );

    final second = planCard(
      format: PitchFormat.futsal,
      slots: first.slots,
      playerId: "ali",
      color: CardColor.yellow,
      existingColors: const [CardColor.yellow],
    );
    expect(second.sentOff, isTrue);
    expect(second.sinBin, isFalse);
  });

  test("futsal: the second blue card sends the player off", () {
    const onPitch = {"gk": 0, "ali": 2};

    final first = planCard(
      format: PitchFormat.futsal,
      slots: onPitch,
      playerId: "ali",
      color: CardColor.blue,
      existingColors: const [],
    );
    expect(first.sentOff, isFalse);
    expect(first.sinBin, isFalse);
    expect(first.slots, onPitch);

    final second = planCard(
      format: PitchFormat.futsal,
      slots: onPitch,
      playerId: "ali",
      color: CardColor.blue,
      existingColors: const [CardColor.blue],
    );
    expect(second.sentOff, isTrue);
    expect(second.sinBin, isFalse);
    expect(second.slotBefore, 2);
    expect(second.slots.containsKey("ali"), isFalse);
  });

  test("a two-minute exclusion follows match time and pauses with it", () {
    expect(
      sinBinRemainingSeconds(startedAtSeconds: 60, elapsedSeconds: 60),
      120,
    );
    expect(
      sinBinRemainingSeconds(startedAtSeconds: 60, elapsedSeconds: 90),
      90,
    );
    expect(
      sinBinRemainingSeconds(startedAtSeconds: 60, elapsedSeconds: 180),
      0,
    );
    expect(
      sinBinRemainingSeconds(startedAtSeconds: 60, elapsedSeconds: 50),
      120,
    );
    expect(formatSinBinCountdown(125), "2:05");
    expect(formatSinBinCountdown(0), "0:00");

    const frozen = 12 * 60 + 34;
    expect(
      sinBinRemainingSeconds(startedAtSeconds: 11 * 60, elapsedSeconds: frozen),
      26,
    );
    expect(
      benchStintMinutes(
        onBench: true,
        sentOff: false,
        sinBinActive: false,
        matchStarted: true,
        elapsedSeconds: frozen,
        benchSinceSeconds: 10 * 60,
      ),
      2,
    );
  });

  test("the half-time row sits at the end of its minute", () {
    expect(halfBreakHistoryMinute(0), isNull);
    expect(halfBreakHistoryMinute(40), 1);
    expect(halfBreakHistoryMinute(12 * 60 + 34), 12);
    expect(halfBreakInsertIndex(const [20, 12, 5], 12), 1);
    expect(halfBreakInsertIndex(const [20, 12, 5], 25), 0);
    expect(halfBreakInsertIndex(const [20, null], null), 1);
    expect(halfBreakInsertIndex(const [], 12), 0);
  });

  test("bench minutes ignore sent-off players and an active exclusion", () {
    expect(
      benchStintMinutes(
        onBench: true,
        sentOff: false,
        sinBinActive: false,
        matchStarted: true,
        elapsedSeconds: 10 * 60,
        benchSinceSeconds: 3 * 60,
      ),
      7,
    );
    expect(
      benchStintMinutes(
        onBench: true,
        sentOff: false,
        sinBinActive: false,
        matchStarted: true,
        elapsedSeconds: 10 * 60,
        benchSinceSeconds: null,
      ),
      10,
    );
    expect(
      benchStintMinutes(
        onBench: true,
        sentOff: true,
        sinBinActive: false,
        matchStarted: true,
        elapsedSeconds: 600,
        benchSinceSeconds: 0,
      ),
      isNull,
    );
    expect(
      benchStintMinutes(
        onBench: true,
        sentOff: false,
        sinBinActive: true,
        matchStarted: true,
        elapsedSeconds: 600,
        benchSinceSeconds: 0,
      ),
      isNull,
    );
    expect(
      benchStintMinutes(
        onBench: true,
        sentOff: false,
        sinBinActive: false,
        matchStarted: false,
        elapsedSeconds: 0,
        benchSinceSeconds: null,
      ),
      isNull,
    );
    expect(
      benchStintMinutes(
        onBench: false,
        sentOff: false,
        sinBinActive: false,
        matchStarted: true,
        elapsedSeconds: 600,
        benchSinceSeconds: 0,
      ),
      isNull,
    );
  });

  test("the pitch view cycles and keeps our goal on the expected side", () {
    expect(nextPitchOrientation(PitchOrientation.vertical),
        PitchOrientation.horizontal);
    expect(nextPitchOrientation(PitchOrientation.horizontal),
        PitchOrientation.verticalInverted);
    expect(nextPitchOrientation(PitchOrientation.verticalInverted),
        PitchOrientation.horizontalInverted);
    expect(nextPitchOrientation(PitchOrientation.horizontalInverted),
        PitchOrientation.vertical);

    const gkX = 0.5;
    const gkY = 0.88;
    final horizontal = orientPitchPoint(gkX, gkY, PitchOrientation.horizontal);
    expect(horizontal.x, closeTo(0.12, 0.001));
    expect(horizontal.y, closeTo(0.5, 0.001));

    final inverted =
        orientPitchPoint(gkX, gkY, PitchOrientation.verticalInverted);
    expect(inverted.x, closeTo(0.5, 0.001));
    expect(inverted.y, closeTo(0.12, 0.001));

    final horizontalInverted =
        orientPitchPoint(gkX, gkY, PitchOrientation.horizontalInverted);
    expect(horizontalInverted.x, closeTo(0.88, 0.001));
    expect(horizontalInverted.y, closeTo(0.5, 0.001));
  });

  test("an opponent goal is an undoable history row", () {
    final rows = buildLiveHistory(
      goals: const [],
      subs: const [],
      placements: const [],
      opponentGoals: const [
        StoredOpponentGoal(id: "o1", minute: 18, createdAtMillis: 500),
      ],
      fouls: const [
        StoredFoul(id: "f1", playerId: "ali", minute: 10, createdAtMillis: 100),
      ],
      name: (id) => id,
    );

    expect(rows.first.kind, HistoryKind.opponentGoal);
    expect(rows.first.title, "But adverse");
    expect(rows.first.minute, 18);
    expect(rows.first.opponentGoalId, "o1");
  });

  test("undo restores bench time only for the players who moved", () {
    const squadIds = {"a": "sa", "b": "sb", "c": "sc"};
    const before = {"a": 0};
    const after = {"b": 0};
    final sub = benchSinceWrites(
      squadIdByPlayerPath: squadIds,
      moves: movesForSlotChange(before, after),
      elapsedSeconds: 600,
    );

    expect(sub["sa"], 600);
    expect(sub["sb"], isNull);
    expect(sub.containsKey("sc"), isFalse);

    final undone = benchSinceWrites(
      squadIdByPlayerPath: squadIds,
      moves: movesForSlotChange(after, before),
      elapsedSeconds: 700,
      restoreWhenBenched: const {"b": 120},
    );
    expect(undone["sb"], 120);
    expect(undone["sa"], isNull);
    expect(undone.containsKey("sc"), isFalse);
  });

  test("a half lasts 25 minutes in futsal and 45 on grass", () {
    expect(PitchFormat.futsal.halfLengthMinutes, 25);
    expect(PitchFormat.grass.halfLengthMinutes, 45);
  });

  test("the opponent goal button stays at the bottom left", () {
    const width = 320.0;
    const height = 480.0;
    final box = opponentGoalButtonBox(pitchWidth: width, pitchHeight: height);
    expect(box.left, 6);
    expect(box.top, height - box.height - 6);
    expect(box.width, greaterThan(box.height));
    expect(box.left + box.width, lessThanOrEqualTo(width));
    expect(box.top + box.height, lessThanOrEqualTo(height));
  });
}
