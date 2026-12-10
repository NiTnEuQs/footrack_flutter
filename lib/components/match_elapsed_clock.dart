import "package:flutter/material.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/utils/match_clock.dart";

/// Match clock. Rebuilds itself from [MatchClockController.elapsed]; the rest
/// of the match page does not listen to the ticker.
class MatchElapsedClock extends StatefulWidget {
  const MatchElapsedClock({
    super.key,
    required this.controller,
    required this.status,
    required this.baseSeconds,
    this.segmentStartedAt,
    this.textStyle,
  });

  final MatchClockController controller;
  final MatchStatusEnum status;

  /// Elapsed seconds already stored on the match (`Match.time`).
  final int baseSeconds;

  /// When the current running segment began. Null while paused or stopped.
  final DateTime? segmentStartedAt;

  /// Shared with the other fullscreen top-bar texts so they stay one size.
  final TextStyle? textStyle;

  @override
  State<MatchElapsedClock> createState() => _MatchElapsedClockState();
}

class _MatchElapsedClockState extends State<MatchElapsedClock> {
  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(MatchElapsedClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status ||
        oldWidget.baseSeconds != widget.baseSeconds ||
        oldWidget.segmentStartedAt != widget.segmentStartedAt) {
      _sync();
    }
  }

  void _sync() {
    widget.controller.sync(
      widget.status,
      Duration(seconds: widget.baseSeconds),
      segmentStartedAt: widget.segmentStartedAt,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: widget.controller.elapsed,
      initialData: widget.controller.current,
      builder: (context, _) {
        // The stream only schedules the rebuild. Reading the controller
        // shows a half-time jump on this frame, instead of the previous tick
        // until the next one-second event.
        final shown = widget.controller.current;
        final running = widget.status.runsClock;
        final base = widget.textStyle ??
            Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                );
        return Text(
          formatMatchElapsed(shown),
          style: base?.copyWith(
            color: running ? Colors.red : base.color,
            fontWeight: FontWeight.w700,
          ),
        );
      },
    );
  }
}
