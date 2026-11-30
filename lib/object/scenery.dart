import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/config/common_object_asset.dart';

/// A prop drawn on the ground that players and bullets pass through.
class Scenery extends PositionComponent with Prioritized, Shadowable {
  /// How much of a player behind the prop it has to hide to turn
  /// see-through, how see-through it turns and how fast.
  static const _hiddenShare = .3;
  static const _seeThroughOpacity = .45;
  static const _fadePerSecond = 3.0;

  final CommonObjectAsset asset;

  /// Whether the prop hides a player behind it, and so is drawn
  /// see-through. It fades in and out over a moment.
  bool seeThrough = false;

  Scenery(Vector2 position, this.asset) : super(position: position);

  SpriteComponent? _sprite;

  /// What draws the prop, once it is loaded.
  SpriteComponent? get spriteComponent => _sprite;

  @override
  ({Sprite sprite, Vector2 position, Vector2 size})? get shadowCaster {
    final sprite = _sprite;
    return sprite == null
        ? null
        : (
            sprite: sprite.sprite!,
            position: sprite.position,
            size: sprite.size
          );
  }

  /// Whether the prop is drawn over a good part of a player whose figure is
  /// [body] and whose feet are at [feet], in the parent's coordinates. Only
  /// a player whose feet are behind the prop's is drawn under it.
  bool hides(Rect body, double feet) {
    final sprite = _sprite;
    if (sprite == null || feet >= position.y + size.y) {
      return false;
    }

    final drawn =
        (position + sprite.position).toOffset() & sprite.size.toSize();
    if (!drawn.overlaps(body)) {
      return false;
    }
    final hidden = drawn.intersect(body);
    return hidden.width * hidden.height >=
        body.width * body.height * _hiddenShare;
  }

  @override
  Future<void> onLoad() async {
    size = Vector2(asset.hitbox.$1, asset.hitbox.$2);
    final sprite = await Sprite.load(asset.asset);
    final spriteSize = sprite.originalSize / 2;
    Shadowable.prepare(sprite.image, sprite.srcSize, spriteSize);
    await add(_sprite = SpriteComponent(
      sprite: sprite,
      size: spriteSize,
      // Whole units keep the sprite's pixels even.
      position: Vector2(
        (size.x / 2 - spriteSize.x / 2).roundToDouble(),
        (size.y - spriteSize.y - 1).roundToDouble(),
      ),
    ));

    await super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);

    final sprite = _sprite;
    if (sprite == null) {
      return;
    }
    final target = seeThrough ? _seeThroughOpacity : 1.0;
    final opacity = sprite.opacity;
    if (opacity != target) {
      final step = _fadePerSecond * dt;
      sprite.opacity = (target - opacity).abs() <= step
          ? target
          : opacity + (target > opacity ? step : -step);
    }
  }
}
