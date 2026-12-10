import "package:flutter/material.dart";

enum MatchStatusEnum {
  none,
  playingFirst,
  pausedFirst,

  /// Break between the two halves. The clock is stopped; the match is still underway.
  halfTime,
  playingSecond,
  pausedSecond,
  finished,
}

extension MatchClockStatus on MatchStatusEnum {
  /// True only while a half is actually being played.
  /// Timeouts and a finished match leave the clock frozen.
  bool get runsClock {
    switch (this) {
      case MatchStatusEnum.playingFirst:
      case MatchStatusEnum.playingSecond:
        return true;
      case MatchStatusEnum.none:
      case MatchStatusEnum.pausedFirst:
      case MatchStatusEnum.halfTime:
      case MatchStatusEnum.pausedSecond:
      case MatchStatusEnum.finished:
        return false;
    }
  }
}

extension MatchStatusEnumExtension on MatchStatusEnum? {
  String format() {
    switch (this) {
      case MatchStatusEnum.playingFirst:
        return "1ère mi-temps";
      case MatchStatusEnum.pausedFirst:
        return "1ère mi-temps - Temps mort";
      case MatchStatusEnum.halfTime:
        return "Mi-temps";
      case MatchStatusEnum.playingSecond:
        return "2ème mi-temps";
      case MatchStatusEnum.pausedSecond:
        return "2ème mi-temps - Temps mort";
      default:
        return "Non débuté";
    }
  }

  Icon icon() {
    switch (this) {
      case MatchStatusEnum.playingFirst:
        return const Icon(Icons.hourglass_bottom, color: Colors.lightGreen);
      case MatchStatusEnum.pausedFirst:
        return const Icon(Icons.hourglass_bottom, color: Colors.red);
      case MatchStatusEnum.halfTime:
        return const Icon(Icons.timelapse, color: Colors.red);
      case MatchStatusEnum.playingSecond:
        return const Icon(Icons.hourglass_full, color: Colors.lightGreen);
      case MatchStatusEnum.pausedSecond:
        return const Icon(Icons.hourglass_full, color: Colors.red);
      default:
        return const Icon(Icons.question_mark, color: Colors.red);
    }
  }
}
