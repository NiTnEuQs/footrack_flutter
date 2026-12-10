import "package:flutter/material.dart";
import "package:footrack_front/pages/match/domain/pitch_formations.dart";

class PitchPlayer {
  const PitchPlayer({
    required this.id,
    required this.name,
    required this.goalkeeper,
  });

  final String id;
  final String name;
  final bool goalkeeper;
}

String shortPitchName(String name) {
  final trimmed = name.trim();
  if (trimmed.length <= 10) return trimmed;
  return "${trimmed.substring(0, 9)}…";
}

/// The pitch. A short tap scores (or picks a passer). A drag moves the player.
class PitchBoard extends StatelessWidget {
  const PitchBoard({
    super.key,
    required this.slots,
    required this.playersBySlot,
    required this.onTapPlayer,
    required this.onDropOnPlayer,
    required this.onDropOnSlot,
    this.highlightedPlayerId,
  });

  final List<PitchSlot> slots;
  final Map<int, PitchPlayer> playersBySlot;
  final ValueChanged<String> onTapPlayer;
  final void Function(String draggedId, String targetId) onDropOnPlayer;
  final void Function(String draggedId, int slotIndex) onDropOnSlot;
  final String? highlightedPlayerId;

  static const double chipSize = 56;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        return Stack(
          children: [
            const CustomPaint(
              painter: _PitchPainter(),
              child: SizedBox.expand(),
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
    final left = (slot.x * width - chipSize / 2).clamp(0.0, width - chipSize);
    final top = (slot.y * height - chipSize / 2).clamp(0.0, height - chipSize);
    final player = playersBySlot[slot.index];
    return Positioned(
      left: left,
      top: top,
      width: chipSize,
      height: chipSize,
      child: player == null
          ? _EmptySlot(
              slot: slot,
              onDrop: (draggedId) => onDropOnSlot(draggedId, slot.index),
            )
          : _FieldPlayer(
              player: player,
              highlighted: player.id == highlightedPlayerId,
              onTap: () => onTapPlayer(player.id),
              onDrop: (draggedId) => onDropOnPlayer(draggedId, player.id),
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
  });

  final PitchPlayer player;
  final bool highlighted;
  final VoidCallback onTap;
  final ValueChanged<String> onDrop;

  @override
  Widget build(BuildContext context) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != player.id,
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidate, rejected) {
        return Draggable<String>(
          data: player.id,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          maxSimultaneousDrags: 1,
          feedback: _PlayerDisc(
            player: player,
            highlighted: highlighted,
            lifting: true,
          ),
          childWhenDragging: const _GhostDisc(),
          child: GestureDetector(
            onTap: onTap,
            child: _PlayerDisc(
              player: player,
              highlighted: highlighted || candidate.isNotEmpty,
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
    required this.onDrop,
  });

  final PitchSlot slot;
  final ValueChanged<String> onDrop;

  @override
  Widget build(BuildContext context) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidate, rejected) {
        final hot = candidate.isNotEmpty;
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: hot ? const Color(0x55FFFFFF) : const Color(0x22FFFFFF),
            border: Border.all(
              color: Colors.white,
              width: hot ? 2 : 1,
            ),
          ),
          child: Center(
            child: Text(
              slot.goalkeeper ? "GB" : "",
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlayerDisc extends StatelessWidget {
  const _PlayerDisc({
    required this.player,
    required this.highlighted,
    this.lifting = false,
  });

  final PitchPlayer player;
  final bool highlighted;
  final bool lifting;

  @override
  Widget build(BuildContext context) {
    final goalkeeper = player.goalkeeper;
    return Material(
      color: Colors.transparent,
      child: Container(
        width: PitchBoard.chipSize,
        height: PitchBoard.chipSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: goalkeeper ? const Color(0xFFF9A825) : Colors.white,
          border: Border.all(
            color: highlighted ? const Color(0xFF1565C0) : const Color(0xFF1B1B1B),
            width: highlighted ? 3 : 1,
          ),
          boxShadow: lifting
              ? const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Text(
            shortPitchName(player.name),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF1B1B1B),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1.05,
            ),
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
      width: PitchBoard.chipSize,
      height: PitchBoard.chipSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0x33FFFFFF),
        border: Border.all(color: Colors.white54),
      ),
    );
  }
}

class _PitchPainter extends CustomPainter {
  const _PitchPainter();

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
    final midY = inset.center.dy;
    canvas.drawLine(Offset(inset.left, midY), Offset(inset.right, midY), line);
    canvas.drawCircle(inset.center, inset.shortestSide * 0.12, line);
    _penaltyBox(canvas, inset, line, top: true);
    _penaltyBox(canvas, inset, line, top: false);
  }

  void _penaltyBox(Canvas canvas, Rect inset, Paint line, {required bool top}) {
    final boxHeight = inset.height * 0.16;
    final boxWidth = inset.width * 0.52;
    final left = inset.center.dx - boxWidth / 2;
    final topY = top ? inset.top : inset.bottom - boxHeight;
    canvas.drawRect(Rect.fromLTWH(left, topY, boxWidth, boxHeight), line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
