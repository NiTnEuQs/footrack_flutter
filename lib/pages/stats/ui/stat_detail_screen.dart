import "package:fl_chart/fl_chart.dart";
import "package:flutter/material.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/pages/stats/domain/season_stats.dart";

/// Ranking, when the stat is per player, and one point per match.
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
                : _MatchLine(plots: ordered),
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

class _MatchLine extends StatelessWidget {
  const _MatchLine({required this.plots});

  final List<MatchPlot> plots;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    var peak = 0.0;
    for (final plot in plots) {
      if (plot.value > peak) peak = plot.value;
    }
    final step = chartTickStep(peak);
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: chartAxisMax(peak),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var index = 0; index < plots.length; index++)
                FlSpot(index.toDouble(), plots[index].value),
            ],
            isCurved: true,
            preventCurveOverShooting: true,
            color: color,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: true),
          ),
        ],
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: step,
              getTitlesWidget: (value, _) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    chartTickLabel(value),
                    style: const TextStyle(fontSize: 11),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 28,
              getTitlesWidget: (value, _) {
                final index = value.toInt();
                if (index < 0 || index >= plots.length) {
                  return const SizedBox.shrink();
                }
                if (value != index.toDouble()) return const SizedBox.shrink();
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
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) {
              return [
                for (final spot in spots)
                  LineTooltipItem(
                    "${plots[spot.x.toInt()].label}\n${chartTickLabel(plots[spot.x.toInt()].value)}",
                    const TextStyle(color: Colors.white, fontSize: 12),
                  ),
              ];
            },
          ),
        ),
      ),
    );
  }
}
