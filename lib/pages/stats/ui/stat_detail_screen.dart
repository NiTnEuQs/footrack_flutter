import "package:fl_chart/fl_chart.dart";
import "package:flutter/material.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/pages/stats/domain/season_stats.dart";

/// Ranking, when the stat is per player, and one bar per match.
class StatDetailScreen extends StatelessWidget {
  const StatDetailScreen({
    super.key,
    required this.title,
    required this.unit,
    required this.plots,
    this.ranking = const [],
  });

  final String title;
  final String unit;
  final List<MatchPlot> plots;
  final List<RankedTotal> ranking;

  @override
  Widget build(BuildContext context) {
    final ordered = plotsInOrder(plots);
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.m),
        children: [
          Text(
            "Matchs",
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: Spacing.s),
          SizedBox(
            height: 220,
            child: ordered.isEmpty
                ? Center(
                    child: Text(
                      "Aucun match",
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : _MatchBars(plots: ordered),
          ),
          if (ranking.isNotEmpty) ...[
            const SizedBox(height: Spacing.m),
            Text(
              "Classement",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: Spacing.xs),
            for (var index = 0; index < ranking.length; index++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text("${index + 1}"),
                title: Text(ranking[index].name),
                trailing: Text("${ranking[index].total} $unit"),
              ),
          ],
        ],
      ),
    );
  }
}

class _MatchBars extends StatelessWidget {
  const _MatchBars({required this.plots});

  final List<MatchPlot> plots;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return BarChart(
      BarChartData(
        barGroups: [
          for (var index = 0; index < plots.length; index++)
            BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: plots[index].value,
                  color: color,
                  width: plots.length > 8 ? 8 : 14,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
                ),
              ],
            ),
        ],
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 28),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= plots.length) {
                  return const SizedBox.shrink();
                }
                if (plots.length > 6 && index.isOdd) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    plots[index].label,
                    style: const TextStyle(fontSize: 9),
                  ),
                );
              },
            ),
          ),
        ),
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final plot = plots[group.x];
              return BarTooltipItem(
                "${plot.label}\n${plot.value}",
                const TextStyle(color: Colors.white, fontSize: 12),
              );
            },
          ),
        ),
      ),
    );
  }
}
