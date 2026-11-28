import 'package:flame/components.dart';

class Cloud extends SpriteComponent with HasGameReference {
  final double speed;

  Cloud(this.speed, Sprite sprite, Vector2 position)
      : super(sprite: sprite, position: position, anchor: Anchor.bottomCenter);

  @override
  void update(double dt) {
    position.x += speed * dt;

    // The position is relative to the sky, whose middle is in the middle of
    // the screen, so the screen's right edge is checked on screen.
    if (absoluteTopLeftPosition.x > game.size.x) {
      removeFromParent();
    }

    super.update(dt);
  }
}
