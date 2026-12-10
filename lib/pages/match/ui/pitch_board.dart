import "package:flutter/material.dart";
import "package:footrack_front/components/player_photo.dart";
import "package:footrack_front/pages/match/domain/live_discipline.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";
import "package:footrack_front/pages/match/domain/pitch_orientation.dart";

/// Puts the dragged card above the finger. The anchor sits under the card.
Offset feedbackAboveFinger(
  Draggable<Object> draggable,
  BuildContext context,
  Offset position,
) {
  final render = context.findRenderObject();
  if (render is! RenderBox || !render.hasSize) {
    return const Offset(24, 36);
  }
  final size = render.size;
  return Offset(size.width / 2, size.height + 20);
}

class PitchPlayer {
  const PitchPlayer({
    required this.id,
    required this.name,
    required this.goalkeeper,
    this.photoUrl,
    this.cards = const [],
    this.goals = 0,
    this.assists = 0,
    this.sentOff = false,
    this.sinBinLabel,
    this.benchMinutes,
    this.delegate = false,
  });

  final String id;
  final String name;
  final bool goalkeeper;
  final String? photoUrl;
  final List<CardColor> cards;
  final int goals;
  final int assists;
  final bool sentOff;

  /// Countdown such as `1:20` while a two-minute exclusion is running.
  final String? sinBinLabel;

  /// Whole minutes of the current bench stint. Hidden for 0 is not applied here.
  final int? benchMinutes;

  /// Staff member. The card is not the same as a player's.
  final bool delegate;
}

String substitutionHint(String name) {
  final trimmed = name.trim();
  return "⇄ ${trimmed.isEmpty ? "Joueur" : trimmed}";
}

String slotHint({required bool goalkeeper, required int index}) {
  if (goalkeeper) return "Poste GB";
  return "Poste ${index + 1}";
}

String shortPitchName(String name) {
  final trimmed = name.trim();
  if (trimmed.length <= 10) return trimmed;
  return "${trimmed.substring(0, 9)}…";
}

/// The pitch. A short tap opens the player actions. A drag moves the player.
class PitchBoard extends StatelessWidget {
  const PitchBoard({
    super.key,
    required this.slots,
    required this.playersBySlot,
    required this.onTapPlayer,
    required this.onDropOnPlayer,
    required this.onDropOnSlot,
    this.highlightedPlayerId,
    this.onDragChanged,
    this.dropHint,
    this.orientation = PitchOrientation.vertical,
    this.blockedSlots = const {},
  });

  final List<PitchSlot> slots;
  final Map<int, PitchPlayer> playersBySlot;
  final ValueChanged<String> onTapPlayer;
  final void Function(String draggedId, String targetId) onDropOnPlayer;
  final void Function(String draggedId, int slotIndex) onDropOnSlot;
  final String? highlightedPlayerId;
  final ValueChanged<bool>? onDragChanged;
  final ValueNotifier<String?>? dropHint;
  final PitchOrientation orientation;

  /// Empty marks a sending-off left behind. A drop on one is refused.
  final Set<int> blockedSlots;

  static const double chipWidth = 72;
  static const double chipHeight = 84;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        return Stack(
          children: [
            CustomPaint(
              painter: _PitchPainter(
                sideways: pitchOrientationIsSideways(orientation),
              ),
              child: const SizedBox.expand(),
            ),
            for (final slot in slots)
              _positionedSlot(
                slot: slot,
                width: width,
                height: height,
              ),
          ],
        );
      },
    );
  }

  Widget _positionedSlot({
    required PitchSlot slot,
    required double width,
    required double height,
  }) {
    final point = orientPitchPoint(slot.x, slot.y, orientation);
    final left =
        (point.x * width - chipWidth / 2).clamp(0.0, width - chipWidth);
    final top =
        (point.y * height - chipHeight / 2).clamp(0.0, height - chipHeight);
    final player = playersBySlot[slot.index];
    final blocked = player == null && blockedSlots.contains(slot.index);
    return Positioned(
      left: left,
      top: top,
      width: chipWidth,
      height: chipHeight,
      child: player == null
          ? _EmptySlot(
              slot: slot,
              blocked: blocked,
              onDrop: (draggedId) => onDropOnSlot(draggedId, slot.index),
              dropHint: dropHint,
            )
          : _FieldPlayer(
              player: player,
              highlighted: player.id == highlightedPlayerId,
              onTap: () => onTapPlayer(player.id),
              onDrop: (draggedId) => onDropOnPlayer(draggedId, player.id),
              onDragChanged: onDragChanged,
              dropHint: dropHint,
            ),
    );
  }
}

class _FieldPlayer extends StatelessWidget {
  const _FieldPlayer({
    required this.player,
    required this.highlighted,
    required this.onTap,
    required this.onDrop,
    required this.onDragChanged,
    required this.dropHint,
  });

  final PitchPlayer player;
  final bool highlighted;
  final VoidCallback onTap;
  final ValueChanged<String> onDrop;
  final ValueChanged<bool>? onDragChanged;
  final ValueNotifier<String?>? dropHint;

  @override
  Widget build(BuildContext context) {
    final label = substitutionHint(player.name);
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != player.id,
      onMove: (_) => dropHint?.value = label,
      onLeave: (_) => _clearHint(dropHint, label),
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidate, rejected) {
        final hot = candidate.isNotEmpty;
        return Draggable<String>(
          data: player.id,
          dragAnchorStrategy: feedbackAboveFinger,
          maxSimultaneousDrags: player.sentOff ? 0 : 1,
          onDragStarted: () => onDragChanged?.call(true),
          onDragEnd: (_) {
            dropHint?.value = null;
            onDragChanged?.call(false);
          },
          feedback: _HintedDisc(
            hint: dropHint,
            player: player,
            highlighted: highlighted,
          ),
          childWhenDragging: const _GhostDisc(),
          child: GestureDetector(
            onTap: onTap,
            child: _PlayerDisc(
              player: player,
              highlighted: highlighted || hot,
              hot: hot,
            ),
          ),
        );
      },
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot({
    required this.slot,
    required this.blocked,
    required this.onDrop,
    required this.dropHint,
  });

  final PitchSlot slot;
  final bool blocked;
  final ValueChanged<String> onDrop;
  final ValueNotifier<String?>? dropHint;

  @override
  Widget build(BuildContext context) {
    final label = blocked
        ? "Poste bloqué"
        : slotHint(goalkeeper: slot.goalkeeper, index: slot.index);
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => !blocked,
      onMove: (_) => dropHint?.value = label,
      onLeave: (_) => _clearHint(dropHint, label),
      onAcceptWithDetails: (details) {
        if (!blocked) onDrop(details.data);
      },
      builder: (context, candidate, rejected) {
        final hot = !blocked && candidate.isNotEmpty;
        return Center(
          child: Semantics(
            label: blocked ? "poste bloqué" : label,
            child: SizedBox(
              width: 44,
              height: 44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: blocked
                      ? const Color(0x66C62828)
                      : hot
                          ? const Color(0xAAFFF59D)
                          : const Color(0x22FFFFFF),
                  border: Border.all(
                    color: blocked
                        ? const Color(0xFFC62828)
                        : hot
                            ? const Color(0xFFF9A825)
                            : Colors.white,
                    width: blocked || hot ? 3 : 1,
                  ),
                ),
                child: Center(
                  child: blocked
                      ? const Icon(
                          Icons.block,
                          key: ValueKey("blocked-slot"),
                          color: Colors.white,
                          size: 22,
                        )
                      : Text(
                          slot.goalkeeper ? "GB" : "",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

void _clearHint(ValueNotifier<String?>? hint, String label) {
  if (hint?.value == label) hint?.value = null;
}

class _HintedDisc extends StatelessWidget {
  const _HintedDisc({
    required this.hint,
    required this.player,
    required this.highlighted,
  });

  final ValueNotifier<String?>? hint;
  final PitchPlayer player;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final listenable = hint;
    if (listenable == null) {
      return _PlayerDisc(
          player: player, highlighted: highlighted, lifting: true);
    }
    return ValueListenableBuilder<String?>(
      valueListenable: listenable,
      builder: (context, value, _) {
        return _PlayerDisc(
          player: player,
          highlighted: highlighted,
          lifting: true,
          hint: value,
        );
      },
    );
  }
}

class _PlayerDisc extends StatelessWidget {
  const _PlayerDisc({
    required this.player,
    required this.highlighted,
    this.hot = false,
    this.lifting = false,
    this.hint,
  });

  final PitchPlayer player;
  final bool highlighted;
  final bool hot;
  final bool lifting;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final goalkeeper = player.goalkeeper;
    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: hot
                        ? const Color(0xFFF9A825)
                        : player.delegate
                            ? const Color(0xFFF9A825)
                            : highlighted
                                ? const Color(0xFF1565C0)
                                : (goalkeeper
                                    ? const Color(0xFFF9A825)
                                    : Colors.white),
                    width: hot || highlighted
                        ? 4
                        : player.delegate
                            ? 3
                            : 2,
                  ),
                  boxShadow: hot
                      ? const [
                          BoxShadow(
                            color: Color(0xCCF9A825),
                            blurRadius: 12,
                            spreadRadius: 2,
                          ),
                        ]
                      : lifting
                          ? const [
                              BoxShadow(
                                color: Color(0x66000000),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ]
                          : null,
                ),
                child: PlayerPhoto(
                  photoUrl: player.photoUrl,
                  size: 44,
                  backgroundColor: goalkeeper
                      ? const Color(0xFFF9A825)
                      : const Color(0xFF37474F),
                ),
              ),
              if (player.delegate)
                const Positioned(
                  right: -4,
                  bottom: -2,
                  child: Icon(
                    Icons.shield,
                    size: 14,
                    color: Color(0xFFF9A825),
                  ),
                ),
              if (player.cards.isNotEmpty)
                Positioned(
                  right: -4,
                  top: -2,
                  child: _CardMarks(colors: player.cards),
                ),
              if (player.goals > 0)
                Positioned(
                  left: -4,
                  bottom: -2,
                  child: _CountBadge(
                    countKey: "goals-${player.goals}",
                    count: player.goals,
                    semantics: "buts ${player.goals}",
                    color: const Color(0xFF2E7D32),
                  ),
                ),
              if (player.assists > 0)
                Positioned(
                  left: player.goals > 0 ? 12 : -4,
                  bottom: -2,
                  child: _CountBadge(
                    countKey: "assists-${player.assists}",
                    count: player.assists,
                    semantics: "passes ${player.assists}",
                    color: const Color(0xFF1565C0),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            shortPitchName(player.name),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.05,
              shadows: [
                Shadow(color: Color(0xCC000000), blurRadius: 3),
              ],
            ),
          ),
          if (hint != null)
            Text(
              hint!,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                height: 1.05,
                shadows: [
                  Shadow(color: Color(0xCC000000), blurRadius: 4),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CardMarks extends StatelessWidget {
  const _CardMarks({required this.colors});

  final List<CardColor> colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < colors.length; index++)
          Semantics(
            label: "carton ${colors[index].storageValue}",
            child: Container(
              key: ValueKey("card-$index-${colors[index].storageValue}"),
              width: 8,
              height: 10,
              margin: const EdgeInsets.only(bottom: 1),
              decoration: BoxDecoration(
                color: _cardPaint(colors[index]),
                borderRadius: BorderRadius.circular(1),
                border: Border.all(color: Colors.black54, width: 0.5),
              ),
            ),
          ),
      ],
    );
  }
}

Color _cardPaint(CardColor color) {
  switch (color) {
    case CardColor.blue:
      return const Color(0xFF1565C0);
    case CardColor.yellow:
      return const Color(0xFFF9A825);
    case CardColor.red:
      return const Color(0xFFC62828);
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({
    required this.countKey,
    required this.count,
    required this.semantics,
    required this.color,
  });

  final String countKey;
  final int count;
  final String semantics;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semantics,
      child: Container(
        key: ValueKey(countKey),
        width: 16,
        height: 16,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
        child: Text(
          "$count",
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _GhostDisc extends StatelessWidget {
  const _GhostDisc();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0x33FFFFFF),
        border: Border.all(color: Colors.white54),
      ),
    );
  }
}

class _PitchPainter extends CustomPainter {
  const _PitchPainter({required this.sideways});

  final bool sideways;

  @override
  void paint(Canvas canvas, Size size) {
    final grass = Paint()..color = const Color(0xFF1B7A3A);
    final line = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      grass,
    );
    final inset = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    canvas.drawRect(inset, line);
    canvas.drawCircle(inset.center, inset.shortestSide * 0.12, line);
    if (sideways) {
      final midX = inset.center.dx;
      canvas.drawLine(
        Offset(midX, inset.top),
        Offset(midX, inset.bottom),
        line,
      );
      _penaltyBoxSide(canvas, inset, line, atStart: true);
      _penaltyBoxSide(canvas, inset, line, atStart: false);
      return;
    }
    final midY = inset.center.dy;
    canvas.drawLine(Offset(inset.left, midY), Offset(inset.right, midY), line);
    _penaltyBox(canvas, inset, line, top: true);
    _penaltyBox(canvas, inset, line, top: false);
  }

  void _penaltyBoxSide(
    Canvas canvas,
    Rect inset,
    Paint line, {
    required bool atStart,
  }) {
    final boxWidth = inset.width * 0.16;
    final boxHeight = inset.height * 0.52;
    final top = inset.center.dy - boxHeight / 2;
    final left = atStart ? inset.left : inset.right - boxWidth;
    canvas.drawRect(Rect.fromLTWH(left, top, boxWidth, boxHeight), line);
  }

  void _penaltyBox(Canvas canvas, Rect inset, Paint line, {required bool top}) {
    final boxHeight = inset.height * 0.16;
    final boxWidth = inset.width * 0.52;
    final left = inset.center.dx - boxWidth / 2;
    final topY = top ? inset.top : inset.bottom - boxHeight;
    canvas.drawRect(Rect.fromLTWH(left, topY, boxWidth, boxHeight), line);
  }

  @override
  bool shouldRepaint(covariant _PitchPainter oldDelegate) =>
      oldDelegate.sideways != sideways;
}
