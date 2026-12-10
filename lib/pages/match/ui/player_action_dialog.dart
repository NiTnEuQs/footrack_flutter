import "package:flutter/material.dart";
import "package:footrack_front/components/player_photo.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";

sealed class PlayerAction {
  const PlayerAction();
}

class GoalAction extends PlayerAction {
  const GoalAction();
}

class FoulAction extends PlayerAction {
  const FoulAction();
}

class CardAction extends PlayerAction {
  const CardAction(this.color);

  final CardColor color;
}

class RemoveFromSheetAction extends PlayerAction {
  const RemoveFromSheetAction();
}

/// One tap on a player opens this. The next tap records the action.
Future<PlayerAction?> showPlayerActions(
  BuildContext context, {
  required String name,
  required String? photoUrl,
  required PitchFormat format,
  bool allowRemove = false,
  bool allowGoal = true,
  bool allowFoul = true,
  int goals = 0,
  int assists = 0,
  int fouls = 0,
  int blueCards = 0,
  int yellowCards = 0,
  int redCards = 0,
}) {
  return showDialog<PlayerAction>(
    context: context,
    builder: (context) {
      return _PlayerActionDialog(
        name: name,
        photoUrl: photoUrl,
        format: format,
        allowRemove: allowRemove,
        allowGoal: allowGoal,
        allowFoul: allowFoul,
        goals: goals,
        assists: assists,
        fouls: fouls,
        blueCards: blueCards,
        yellowCards: yellowCards,
        redCards: redCards,
      );
    },
  );
}

String _countLabel(int count, String one, String many) {
  return "$count ${count > 1 ? many : one}";
}

class _PlayerActionDialog extends StatelessWidget {
  const _PlayerActionDialog({
    required this.name,
    required this.photoUrl,
    required this.format,
    required this.allowRemove,
    required this.allowGoal,
    required this.allowFoul,
    required this.goals,
    required this.assists,
    required this.fouls,
    required this.blueCards,
    required this.yellowCards,
    required this.redCards,
  });

  final String name;
  final String? photoUrl;
  final PitchFormat format;
  final bool allowRemove;
  final bool allowGoal;
  final bool allowFoul;
  final int goals;
  final int assists;
  final int fouls;
  final int blueCards;
  final int yellowCards;
  final int redCards;

  @override
  Widget build(BuildContext context) {
    final label = name.trim().isEmpty ? "Joueur" : name;
    final colors = cardColorsFor(format);
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlayerPhoto(photoUrl: photoUrl, size: 88),
          const SizedBox(height: Spacing.xs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: Spacing.xs2),
          Text(
            "${_countLabel(goals, "but", "buts")} · ${_countLabel(assists, "passe", "passes")} · ${_countLabel(fouls, "faute", "fautes")}",
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Text(
            [
              if (format == PitchFormat.futsal)
                _countLabel(blueCards, "bleu", "bleus"),
              _countLabel(yellowCards, "jaune", "jaunes"),
              _countLabel(redCards, "rouge", "rouges"),
            ].join(" · "),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: Spacing.s),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              "Carton",
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: Spacing.xs2),
          Row(
            children: [
              for (var index = 0; index < colors.length; index++) ...[
                if (index > 0) const SizedBox(width: Spacing.xs3),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _actionColor(colors[index]),
                      foregroundColor: colors[index] == CardColor.yellow
                          ? const Color(0xFF1B1B1B)
                          : Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      minimumSize: const Size(0, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () =>
                        Navigator.pop(context, CardAction(colors[index])),
                    child: Text(
                      colors[index].label,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (allowFoul) ...[
            const SizedBox(height: Spacing.xs),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, const FoulAction()),
                icon: const Icon(Icons.sports),
                label: const Text("Faute"),
              ),
            ),
          ],
          if (allowGoal) ...[
            const SizedBox(height: Spacing.s),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(context, const GoalAction()),
                icon: const Icon(Icons.sports_soccer),
                label: const Text("But"),
              ),
            ),
          ],
          if (allowRemove) ...[
            const SizedBox(height: Spacing.xs2),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () =>
                    Navigator.pop(context, const RemoveFromSheetAction()),
                child: const Text(
                  "Retirer de la feuille",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Color _actionColor(CardColor color) {
  switch (color) {
    case CardColor.blue:
      return const Color(0xFF1565C0);
    case CardColor.yellow:
      return const Color(0xFFF9A825);
    case CardColor.red:
      return const Color(0xFFC62828);
  }
}
