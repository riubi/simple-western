import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/movement_limiter.dart';

/// Keeps movers inside the component's bounds.
mixin Borderable on PositionComponent implements MovementLimiter {
  @override
  Offset limitMovement(PositionComponent mover, Offset delta) {
    var limited = delta;

    if (limited.dy != 0) {
      final top = mover.position.y + limited.dy;
      final bottom = top + mover.size.y;

      if (top < 0 || bottom > size.y) {
        limited = Offset(limited.dx, 0);
      }
    }

    if (limited.dx != 0) {
      final left = mover.position.x + limited.dx;
      final right = left + mover.size.x;

      if (left < 0 || right > size.x) {
        limited = Offset(0, limited.dy);
      }
    }

    return limited;
  }
}
