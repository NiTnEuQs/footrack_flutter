import "dart:async";

import "package:flutter/material.dart";
import "package:footrack_front/components/match_result_display.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/enums/match_type_enum.dart";
import "package:footrack_front/utils/match_clock.dart";

class CalendarListItem extends StatelessWidget {
  const CalendarListItem({
    super.key,
    required this.scoreTeamLeft,
    required this.scoreTeamRight,
    required this.nameTeamLeft,
    required this.nameTeamRight,
    this.type,
    this.date,
    this.status = MatchStatusEnum.none,
    this.elapsedSeconds = 0,
    this.segmentStartedAt,
    this.backgroundColor,
    this.onClick,
    this.onLongClick,
  });

  final int scoreTeamLeft;
  final int scoreTeamRight;
  final String nameTeamLeft;
  final String nameTeamRight;
  final MatchTypeEnum? type;
  final DateTime? date;
  final MatchStatusEnum status;
  final int elapsedSeconds;
  final DateTime? segmentStartedAt;
  final Color? backgroundColor;
  final Function()? onClick;
  final Function()? onLongClick;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: backgroundColor,
      clipBehavior: Clip.hardEdge,
      child: InkWell(
        onTap: onClick,
        onLongPress: onLongClick,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(Spacing.m),
              child: MatchResultDisplay(
                nameTeamLeft: nameTeamLeft,
                nameTeamRight: nameTeamRight,
                scoreTeamLeft: scoreTeamLeft,
                scoreTeamRight: scoreTeamRight,
                date: date,
                aboveScore: _listMark(
                  context,
                  status: status,
                  elapsedSeconds: elapsedSeconds,
                  segmentStartedAt: segmentStartedAt,
                ),
              ),
            ),
            if (type != null)
              Positioned(
                right: -Spacing.xs,
                bottom: -Spacing.xs,
                child: Icon(
                  type.iconData(),
                  color: type.iconColor().withAlpha(150),
                  size: Spacing.xl3,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget? _listMark(
  BuildContext context, {
  required MatchStatusEnum status,
  required int elapsedSeconds,
  required DateTime? segmentStartedAt,
}) {
  switch (status) {
    case MatchStatusEnum.none:
      return null;
    case MatchStatusEnum.finished:
      return Text(
        "Match terminé",
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.black,
              fontWeight: FontWeight.w700,
            ),
      );
    case MatchStatusEnum.halfTime:
      return Text(
        "Mi-temps",
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.red,
              fontWeight: FontWeight.w700,
            ),
      );
    case MatchStatusEnum.playingFirst:
    case MatchStatusEnum.playingSecond:
      return _StatusRow(
        icon: Icons.circle,
        iconSize: 9,
        clock: _ListMatchClock(
          status: status,
          baseSeconds: elapsedSeconds,
          segmentStartedAt: segmentStartedAt,
        ),
      );
    case MatchStatusEnum.pausedFirst:
    case MatchStatusEnum.pausedSecond:
      return _StatusRow(
        icon: Icons.pause,
        iconSize: 14,
        clock: _ListMatchClock(
          status: status,
          baseSeconds: elapsedSeconds,
          segmentStartedAt: segmentStartedAt,
        ),
      );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.iconSize,
    required this.clock,
  });

  final IconData icon;
  final double iconSize;
  final Widget clock;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: iconSize, color: Colors.red),
        const SizedBox(width: 4),
        clock,
      ],
    );
  }
}

class _ListMatchClock extends StatefulWidget {
  const _ListMatchClock({
    required this.status,
    required this.baseSeconds,
    this.segmentStartedAt,
  });

  final MatchStatusEnum status;
  final int baseSeconds;
  final DateTime? segmentStartedAt;

  @override
  State<_ListMatchClock> createState() => _ListMatchClockState();
}

class _ListMatchClockState extends State<_ListMatchClock> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void didUpdateWidget(_ListMatchClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) _arm();
  }

  void _arm() {
    _timer?.cancel();
    _timer = null;
    if (!widget.status.runsClock) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Duration _elapsed() {
    final stored = Duration(seconds: widget.baseSeconds);
    if (!widget.status.runsClock) return stored;
    final started = widget.segmentStartedAt;
    if (started == null) return stored;
    final delta = DateTime.now().difference(started);
    if (delta.isNegative) return stored;
    return stored + delta;
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      formatMatchElapsed(_elapsed()),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Colors.red,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}
