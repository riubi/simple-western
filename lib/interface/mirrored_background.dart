import 'dart:ui';

import 'package:flame/components.dart';

/// A sprite at its own size with a mirrored copy on each side, so a screen
/// wider than the sprite sees it go on without a seam instead of its edges.
class MirroredBackground extends PositionComponent {
  final Sprite sprite;

  MirroredBackground(this.sprite, {super.anchor, super.position})
      : super(size: sprite.originalSize);

  @override
  void render(Canvas canvas) {
    sprite.render(canvas, size: size);

    // Flipping around x = 0 draws a copy on the left; shifting by two widths
    // first puts it on the right.
    for (final shift in [0.0, size.x * 2]) {
      canvas
        ..save()
        ..translate(shift, 0)
        ..scale(-1, 1);
      sprite.render(canvas, size: size);
      canvas.restore();
    }
  }
}
