/// One match on a stat chart. [date] orders the x axis.
class MatchPlot {
  const MatchPlot({
    required this.date,
    required this.label,
    required this.value,
  });

  final DateTime date;
  final String label;
  final double value;
}

class RankedTotal {
  const RankedTotal({
    required this.id,
    required this.name,
    required this.total,
  });

  final String id;
  final String name;
  final int total;
}

class PlayerTotals {
  const PlayerTotals({
    this.goals = 0,
    this.assists = 0,
    this.fouls = 0,
    this.blueCards = 0,
    this.yellowCards = 0,
    this.redCards = 0,
    this.playingMinutes = 0,
  });

  final int goals;
  final int assists;
  final int fouls;
  final int blueCards;
  final int yellowCards;
  final int redCards;
  final int playingMinutes;

  int get cards => blueCards + yellowCards + redCards;

  PlayerTotals operator +(PlayerTotals other) {
    return PlayerTotals(
      goals: goals + other.goals,
      assists: assists + other.assists,
      fouls: fouls + other.fouls,
      blueCards: blueCards + other.blueCards,
      yellowCards: yellowCards + other.yellowCards,
      redCards: redCards + other.redCards,
      playingMinutes: playingMinutes + other.playingMinutes,
    );
  }
}

/// Space between Y ticks so a count chart stays readable.
double chartTickStep(double peak) {
  if (peak <= 6) return 1;
  if (peak <= 16) return 2;
  if (peak <= 40) return 5;
  if (peak <= 80) return 10;
  if (peak <= 200) return 20;
  return 50;
}

/// Top of the Y axis, on a whole tick, with room above the highest point.
double chartAxisMax(double peak) {
  if (peak <= 0) return 1;
  final step = chartTickStep(peak);
  final max = (peak / step).ceil() * step;
  if (max <= peak) return max + step;
  return max;
}

/// Axis and tooltip text. Counts have no decimal.
String chartTickLabel(double value) {
  return value.round().toString();
}

/// Oldest match first. Equal dates keep their relative order.
List<MatchPlot> plotsInOrder(List<MatchPlot> plots) {
  final next = [...plots];
  next.sort((a, b) => a.date.compareTo(b.date));
  return next;
}

/// Highest total first. Equal totals fall back to the name.
List<RankedTotal> rankTotals(
  Map<String, int> totals,
  Map<String, String> names,
) {
  final rows = <RankedTotal>[
    for (final entry in totals.entries)
      if (entry.value > 0)
        RankedTotal(
          id: entry.key,
          name: names[entry.key] ?? "Joueur",
          total: entry.value,
        ),
  ];
  rows.sort((a, b) {
    final byTotal = b.total.compareTo(a.total);
    if (byTotal != 0) return byTotal;
    return a.name.compareTo(b.name);
  });
  return rows;
}

/// Team rate. Zero matches stay at zero.
double perMatch(int total, int matches) {
  if (matches <= 0 || total <= 0) return 0;
  return total / matches;
}
