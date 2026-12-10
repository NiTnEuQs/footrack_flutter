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

/// One tap on a player opens this. The next tap records the action.
Future<PlayerAction?> showPlayerActions(
  BuildContext context, {
  required String name,
  required String? photoUrl,
  required PitchFormat format,
}) {
  return showDialog<PlayerAction>(
    context: context,
    builder: (context) {
      return _PlayerActionDialog(
        name: name,
        photoUrl: photoUrl,
        format: format,
      );
    },
  );
}

class _PlayerActionDialog extends StatelessWidget {
  const _PlayerActionDialog({
    required this.name,
    required this.photoUrl,
    required this.format,
  });

  final String name;
  final String? photoUrl;
  final PitchFormat format;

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
          const SizedBox(height: Spacing.s),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(context, const GoalAction()),
              icon: const Icon(Icons.sports_soccer),
              label: const Text("But"),
            ),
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
              for (final color in colors)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: Spacing.xs2),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _actionColor(color),
                        foregroundColor: color == CardColor.yellow
                            ? const Color(0xFF1B1B1B)
                            : Colors.white,
                      ),
                      onPressed: () =>
                          Navigator.pop(context, CardAction(color)),
                      child: Text(color.label),
                    ),
                  ),
                ),
            ],
          ),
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
