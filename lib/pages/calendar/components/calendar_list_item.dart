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
                aboveScore: matchIsUnderway(status)
                    ? _ListMatchClock(
                        status: status,
                        baseSeconds: elapsedSeconds,
                        segmentStartedAt: segmentStartedAt,
                      )
                    : null,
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
            color: widget.status.runsClock ? Colors.red : Colors.black,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}
