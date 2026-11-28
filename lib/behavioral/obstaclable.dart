import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/movement_limiter.dart';

/// A solid object: a mover can come up to it and slide along it, but not
/// step into it.
mixin Obstaclable on PositionComponent implements MovementLimiter {
  @override
  Offset limitMovement(Rect mover, Offset delta) =>
      blockedBy(footprint, mover, delta);

  /// The part of [delta] that takes [mover] up to [obstacle] but not into
  /// it. Each axis is checked on its own, so a mover pushing diagonally
  /// still slides along the obstacle.
  static Offset blockedBy(Rect obstacle, Rect mover, Offset delta) {
    const tolerance = MovementLimiter.tolerance;
    // A mover already inside, say one that something fell on, can walk out.
    if (mover.deflate(tolerance).overlaps(obstacle)) {
      return delta;
    }

    bool across(double start, double end, double obstacleStart,
            double obstacleEnd) =>
        start < obstacleEnd - tolerance && obstacleStart < end - tolerance;

    var dx = delta.dx;
    if (across(mover.top, mover.bottom, obstacle.top, obstacle.bottom)) {
      if (dx > 0 && mover.right <= obstacle.left + tolerance) {
        dx = min(dx, max(0, obstacle.left - mover.right));
      } else if (dx < 0 && mover.left >= obstacle.right - tolerance) {
        dx = max(dx, min(0, obstacle.right - mover.left));
      }
    }

    final moved = mover.translate(dx, 0);
    var dy = delta.dy;
    if (across(moved.left, moved.right, obstacle.left, obstacle.right)) {
      if (dy > 0 && moved.bottom <= obstacle.top + tolerance) {
        dy = min(dy, max(0, obstacle.top - moved.bottom));
      } else if (dy < 0 && moved.top >= obstacle.bottom - tolerance) {
        dy = max(dy, min(0, obstacle.bottom - moved.top));
      }
    }

    return Offset(dx, dy);
  }
}
