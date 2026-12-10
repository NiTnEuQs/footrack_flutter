import "dart:async";

import "package:footrack_front/enums/match_status_enum.dart";

/// `minutes:seconds` for the match clock. Minutes are not padded so 90:05
/// stays readable; seconds always use two digits.
String formatMatchElapsed(Duration duration) {
  final safe = duration.isNegative ? Duration.zero : duration;
  final minutes = safe.inMinutes;
  final seconds = safe.inSeconds.remainder(60).toString().padLeft(2, "0");
  return "$minutes:$seconds";
}

/// [halfTimeMinutes] is [Match.halfTime]: the minute the second half starts.
Duration secondHalfElapsed(int halfTimeMinutes) {
  if (halfTimeMinutes <= 0) return Duration.zero;
  return Duration(minutes: halfTimeMinutes);
}

/// "Début" / "Temps mort". Finished matches stay stopped.
MatchStatusEnum? statusAfterStartOrPause(MatchStatusEnum status) {
  switch (status) {
    case MatchStatusEnum.none:
      return MatchStatusEnum.playingFirst;
    case MatchStatusEnum.playingFirst:
      return MatchStatusEnum.pausedFirst;
    case MatchStatusEnum.pausedFirst:
      return MatchStatusEnum.playingFirst;
    case MatchStatusEnum.playingSecond:
      return MatchStatusEnum.pausedSecond;
    case MatchStatusEnum.pausedSecond:
      return MatchStatusEnum.playingSecond;
    case MatchStatusEnum.finished:
      return null;
  }
}

/// "Mi-temps" until the second half has started, then "Fin du match".
MatchStatusEnum? statusAfterHalfTimeOrStop(MatchStatusEnum status) {
  switch (status) {
    case MatchStatusEnum.none:
    case MatchStatusEnum.playingFirst:
    case MatchStatusEnum.pausedFirst:
      return MatchStatusEnum.playingSecond;
    case MatchStatusEnum.playingSecond:
    case MatchStatusEnum.pausedSecond:
      return MatchStatusEnum.finished;
    case MatchStatusEnum.finished:
      return null;
  }
}

/// Label of the stop button. Half time stays available through the first half.
String halfTimeOrStopLabel(MatchStatusEnum status) {
  switch (status) {
    case MatchStatusEnum.none:
    case MatchStatusEnum.playingFirst:
    case MatchStatusEnum.pausedFirst:
      return "Mi-temps";
    case MatchStatusEnum.playingSecond:
    case MatchStatusEnum.pausedSecond:
    case MatchStatusEnum.finished:
      return "Fin du match";
  }
}

/// True once the match has started and until it is finished, pause included.
bool matchIsUnderway(MatchStatusEnum status) {
  switch (status) {
    case MatchStatusEnum.playingFirst:
    case MatchStatusEnum.pausedFirst:
    case MatchStatusEnum.playingSecond:
    case MatchStatusEnum.pausedSecond:
      return true;
    case MatchStatusEnum.none:
    case MatchStatusEnum.finished:
      return false;
  }
}

/// Seconds written when the clock status changes.
///
/// Skipping to the second half before kickoff lands on [halfTimeMinutes].
/// Calling half time during the first half keeps [liveSeconds].
int storedSecondsForClockChange({
  required MatchStatusEnum current,
  required MatchStatusEnum next,
  required int storedSeconds,
  required int liveSeconds,
  required int halfTimeMinutes,
}) {
  if (current == MatchStatusEnum.none &&
      next == MatchStatusEnum.playingSecond) {
    return secondHalfElapsed(halfTimeMinutes).inSeconds;
  }
  final halfTimeFromFirst = (current == MatchStatusEnum.playingFirst ||
          current == MatchStatusEnum.pausedFirst) &&
      next == MatchStatusEnum.playingSecond;
  if (halfTimeFromFirst) return liveSeconds < 0 ? 0 : liveSeconds;
  return storedSeconds < 0 ? 0 : storedSeconds;
}

/// Elapsed time derived from the match status.
///
/// [accumulated] is the time already played when the current segment began
/// (or the frozen total while paused or stopped). [segmentStartedAt] is set
/// only while [MatchStatusEnum.runsClock] is true.
class MatchClock {
  const MatchClock({
    this.status = MatchStatusEnum.none,
    this.accumulated = Duration.zero,
    this.segmentStartedAt,
    this.initialized = false,
  });

  final MatchStatusEnum status;
  final Duration accumulated;
  final DateTime? segmentStartedAt;
  final bool initialized;

  bool get isRunning => status.runsClock;

  Duration elapsedAt(DateTime now) {
    final started = segmentStartedAt;
    if (!isRunning || started == null) return accumulated;
    final delta = now.difference(started);
    if (delta.isNegative) return accumulated;
    return accumulated + delta;
  }

  /// Apply a status coming from the match document or from a pause/stop tap.
  ///
  /// The same running status is ignored so a parent rebuild (a goal, a
  /// snapshot echo) does not move the segment start back to zero.
  MatchClock sync({
    required MatchStatusEnum status,
    required Duration stored,
    required DateTime now,
    DateTime? segmentStartedAt,
  }) {
    if (initialized && status == this.status) return this;

    if (status.runsClock) {
      return MatchClock(
        status: status,
        accumulated: stored,
        segmentStartedAt: segmentStartedAt ?? now,
        initialized: true,
      );
    }

    final frozen = initialized && isRunning ? elapsedAt(now) : stored;
    return MatchClock(
      status: status,
      accumulated: frozen,
      segmentStartedAt: null,
      initialized: true,
    );
  }
}

/// One 1 Hz timer. Only the match clock widget listens to [elapsed].
class MatchClockController {
  MatchClockController({
    DateTime Function()? now,
    this.tickEvery = const Duration(seconds: 1),
  }) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final Duration tickEvery;

  final StreamController<Duration> _elapsed =
      StreamController<Duration>.broadcast();
  MatchClock _clock = const MatchClock();
  Timer? _timer;

  Stream<Duration> get elapsed => _elapsed.stream;

  Duration get current => _clock.elapsedAt(_now());

  MatchStatusEnum get status => _clock.status;

  bool get isRunning => _clock.isRunning;

  DateTime? get segmentStartedAt => _clock.segmentStartedAt;

  void sync(MatchStatusEnum status, Duration stored,
      {DateTime? segmentStartedAt}) {
    final next = _clock.sync(
      status: status,
      stored: stored,
      now: _now(),
      segmentStartedAt: segmentStartedAt,
    );
    if (identical(next, _clock)) return;
    _clock = next;
    _alignTimer();
    // Notify after this stack finishes so a sync from didUpdateWidget does
    // not call setState on the StreamBuilder during build.
    scheduleMicrotask(_publish);
  }

  void _alignTimer() {
    if (_clock.isRunning) {
      _timer ??= Timer.periodic(tickEvery, (_) => _publish());
      return;
    }
    _timer?.cancel();
    _timer = null;
  }

  void _publish() {
    if (_elapsed.isClosed) return;
    _elapsed.add(current);
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    if (!_elapsed.isClosed) {
      _elapsed.close();
    }
  }
}
