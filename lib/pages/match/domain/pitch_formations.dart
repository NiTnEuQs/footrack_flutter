/// How many players stand on the pitch, including the goalkeeper.
enum PitchFormat {
  futsal,
  grass,
}

extension PitchFormatDetails on PitchFormat {
  String get storageValue {
    switch (this) {
      case PitchFormat.futsal:
        return "futsal";
      case PitchFormat.grass:
        return "grass";
    }
  }

  int get playersOnField {
    switch (this) {
      case PitchFormat.futsal:
        return 5;
      case PitchFormat.grass:
        return 11;
    }
  }

  /// Length of one half. The second half clock starts at this minute.
  int get halfLengthMinutes {
    switch (this) {
      case PitchFormat.futsal:
        return 25;
      case PitchFormat.grass:
        return 45;
    }
  }

  /// Clock when the match is stopped at full time: two halves.
  int get fullLengthMinutes => halfLengthMinutes * 2;

  String get label {
    switch (this) {
      case PitchFormat.futsal:
        return "Futsal";
      case PitchFormat.grass:
        return "Herbe";
    }
  }
}

/// Missing or unknown values stay on grass: existing matches were 11-a-side.
PitchFormat pitchFormatFromStorage(String? raw) {
  switch (raw) {
    case "futsal":
      return PitchFormat.futsal;
    case "grass":
      return PitchFormat.grass;
    default:
      return PitchFormat.grass;
  }
}

/// Outfield lines run from defense to attack. The goalkeeper is not included.
class FormationSpec {
  const FormationSpec({
    required this.id,
    required this.format,
    required this.lines,
  });

  final String id;
  final PitchFormat format;
  final List<int> lines;

  int get playersOnField => 1 + lines.fold<int>(0, (sum, count) => sum + count);
}

const List<FormationSpec> kFormations = [
  FormationSpec(id: "1-2-1", format: PitchFormat.futsal, lines: [1, 2, 1]),
  FormationSpec(id: "2-2", format: PitchFormat.futsal, lines: [2, 2]),
  FormationSpec(id: "3-1", format: PitchFormat.futsal, lines: [3, 1]),
  FormationSpec(id: "4-4-2", format: PitchFormat.grass, lines: [4, 4, 2]),
  FormationSpec(id: "4-3-3", format: PitchFormat.grass, lines: [4, 3, 3]),
  FormationSpec(id: "4-2-3-1", format: PitchFormat.grass, lines: [4, 2, 3, 1]),
  FormationSpec(id: "3-5-2", format: PitchFormat.grass, lines: [3, 5, 2]),
];

List<FormationSpec> formationsFor(PitchFormat format) {
  return kFormations.where((formation) => formation.format == format).toList();
}

/// Unknown ids fall back to the first formation of [format] (1-2-1 or 4-4-2).
FormationSpec formationFor(PitchFormat format, String? id) {
  final known = formationsFor(format);
  for (final formation in known) {
    if (formation.id == id) return formation;
  }
  return known.first;
}

/// A pitch mark. [y] grows downward: 0 is the opponent goal, 1 is our goal.
class PitchSlot {
  const PitchSlot({
    required this.index,
    required this.x,
    required this.y,
    required this.goalkeeper,
  });

  final int index;
  final double x;
  final double y;
  final bool goalkeeper;
}

/// Slot 0 is always the goalkeeper. The other indexes follow [FormationSpec.lines].
List<PitchSlot> slotsOf(FormationSpec formation) {
  final slots = <PitchSlot>[
    const PitchSlot(index: 0, x: 0.5, y: 0.88, goalkeeper: true),
  ];
  final lineCount = formation.lines.length;
  for (var line = 0; line < lineCount; line++) {
    final count = formation.lines[line];
    final y = lineCount == 1 ? 0.42 : 0.70 - (0.48 * line / (lineCount - 1));
    for (var column = 0; column < count; column++) {
      slots.add(
        PitchSlot(
          index: slots.length,
          x: (column + 1) / (count + 1),
          y: y,
          goalkeeper: false,
        ),
      );
    }
  }
  return slots;
}
