import 'dart:ui';

import 'package:flame/components.dart';

/// Something that restricts how a colliding component may move, such as an
/// obstacle or the arena border.
mixin MovementLimiter {
  /// Returns the part of [delta] that [mover] is allowed to travel.
  Offset limitMovement(PositionComponent mover, Offset delta);
}
