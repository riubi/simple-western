import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/movement_limiter.dart';

/// Keeps movers inside the component's bounds. Its children move in its
/// coordinates, so the bounds start at zero.
mixin Borderable on PositionComponent implements MovementLimiter {
  @override
  Offset limitMovement(Rect mover, Offset delta) => Offset(
        _limit(delta.dx, mover.left, mover.right, size.x),
        _limit(delta.dy, mover.top, mover.bottom, size.y),
      );

  /// A mover that is somehow outside can only come back in.
  static double _limit(double delta, double start, double end, double size) =>
      delta.clamp(min(0, -start), max(0, size - end)).toDouble();
}
