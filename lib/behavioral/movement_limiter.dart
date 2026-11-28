import 'dart:ui';

/// Something that restricts where movers may go, such as an obstacle or the
/// arena border.
mixin MovementLimiter {
  /// Overlaps thinner than this are rounding errors, not a mover inside.
  static const tolerance = .01;

  /// Returns the part of [delta] that a mover whose footprint on the ground
  /// is [mover] may travel. The step is checked as a whole, so however long
  /// a frame takes, a mover can't skip past a limit.
  Offset limitMovement(Rect mover, Offset delta);
}
