import 'package:flame/components.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/config/common_object_asset.dart';

/// A prop drawn on the ground that players and bullets pass through.
class Scenery extends PositionComponent with Prioritized, Shadowable {
  final CommonObjectAsset asset;

  Scenery(Vector2 position, this.asset) : super(position: position);

  @override
  Future<void> onLoad() async {
    size = Vector2(asset.hitbox.$1, asset.hitbox.$2);
    final sprite = await Sprite.load(asset.asset);
    final spriteSize = sprite.originalSize / 2;
    await add(SpriteComponent(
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
}
