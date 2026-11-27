import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/movement_limiter.dart';

/// A solid object: while a mover touches it, the mover can step away from it
/// but not further into it.
mixin Obstaclable on PositionComponent implements MovementLimiter {
  @override
  Offset limitMovement(PositionComponent mover, Offset delta) {
    var limited = delta;

    if (limited.dy != 0 &&
        !_overlapsAfterStepBack(
            position.y, mover.position.y, size.y, mover.size.y, limited.dy)) {
      limited = Offset(limited.dx, 0);
    }

    if (limited.dx != 0 &&
        !_overlapsAfterStepBack(
            position.x, mover.position.x, size.x, mover.size.x, limited.dx)) {
      limited = Offset(0, limited.dy);
    }

    return limited;
  }

  /// Whether the mover would still overlap the obstacle after stepping back
  /// by [delta] along one axis. If it would not, the step goes deeper into
  /// the obstacle.
  bool _overlapsAfterStepBack(double obstacleStart, double moverStart,
      double obstacleSize, double moverSize, double delta) {
    final shiftedStart = obstacleStart + delta;
    return !(shiftedStart > moverStart + moverSize ||
        shiftedStart + obstacleSize < moverStart);
  }
}
