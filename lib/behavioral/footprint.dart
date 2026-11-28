import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

extension Footprint on PositionComponent {
  /// Where the component stands on the ground, in its parent's coordinates:
  /// its hitbox, or the whole component when it has none.
  Rect get footprint {
    final topLeft = positionOfAnchor(Anchor.topLeft);
    final hitbox = children.whereType<RectangleHitbox>().firstOrNull;
    if (hitbox == null) {
      return Rect.fromLTWH(topLeft.x, topLeft.y, width, height);
    }
    return Rect.fromLTWH(
      topLeft.x + hitbox.position.x,
      topLeft.y + hitbox.position.y,
      hitbox.width,
      hitbox.height,
    );
  }
}
