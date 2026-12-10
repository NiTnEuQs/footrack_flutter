/// A mark on the pitch, both axes in 0..1. [y] grows downward.
class PitchPoint {
  const PitchPoint(this.x, this.y);

  final double x;
  final double y;
}

/// Four pitch views. Players stay upright in every one; only the marks move.
enum PitchOrientation {
  vertical,
  horizontal,
  verticalInverted,
  horizontalInverted,
}

PitchOrientation pitchOrientationFromStorage(String? raw) {
  for (final orientation in PitchOrientation.values) {
    if (orientation.name == raw) return orientation;
  }
  return PitchOrientation.vertical;
}

PitchOrientation nextPitchOrientation(PitchOrientation orientation) {
  switch (orientation) {
    case PitchOrientation.vertical:
      return PitchOrientation.horizontal;
    case PitchOrientation.horizontal:
      return PitchOrientation.verticalInverted;
    case PitchOrientation.verticalInverted:
      return PitchOrientation.horizontalInverted;
    case PitchOrientation.horizontalInverted:
      return PitchOrientation.vertical;
  }
}

/// True when the halfway line runs from top to bottom.
bool pitchOrientationIsSideways(PitchOrientation orientation) {
  switch (orientation) {
    case PitchOrientation.vertical:
    case PitchOrientation.verticalInverted:
      return false;
    case PitchOrientation.horizontal:
    case PitchOrientation.horizontalInverted:
      return true;
  }
}

/// Where the opponent-goal button sits, in pixels, top-left of the pitch.
class PitchBox {
  const PitchBox(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;
}

/// A horizontal label in the goal mouth, beside the goalkeeper.
///
/// The anchor is in portrait space (our goal at the bottom), then mapped with
/// [orientPitchPoint], then pulled back inside the pitch. The box itself is
/// never rotated, so the label stays readable.
PitchBox opponentGoalButtonBox({
  required double pitchWidth,
  required double pitchHeight,
  required PitchOrientation orientation,
  double buttonWidth = 112,
  double buttonHeight = 32,
  double margin = 6,
}) {
  final point = orientPitchPoint(0.80, 0.93, orientation);
  var left = point.x * pitchWidth - buttonWidth / 2;
  var top = point.y * pitchHeight - buttonHeight / 2;
  final maxLeft = pitchWidth - buttonWidth - margin;
  final maxTop = pitchHeight - buttonHeight - margin;
  if (left < margin) left = margin;
  if (maxLeft >= margin && left > maxLeft) left = maxLeft;
  if (top < margin) top = margin;
  if (maxTop >= margin && top > maxTop) top = maxTop;
  return PitchBox(left, top, buttonWidth, buttonHeight);
}

/// Maps a portrait mark (y grows toward our goal) into [orientation].
///
/// Horizontal puts our goal on the left. Horizontal inverted puts it on the
/// right. Vertical inverted puts it at the top.
PitchPoint orientPitchPoint(double x, double y, PitchOrientation orientation) {
  switch (orientation) {
    case PitchOrientation.vertical:
      return PitchPoint(x, y);
    case PitchOrientation.horizontal:
      return PitchPoint(1 - y, x);
    case PitchOrientation.verticalInverted:
      return PitchPoint(1 - x, 1 - y);
    case PitchOrientation.horizontalInverted:
      return PitchPoint(y, 1 - x);
  }
}
