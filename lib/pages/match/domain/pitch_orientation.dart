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
