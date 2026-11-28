import 'package:flame/components.dart';

/// Something flat on the ground, such as stones or a skull: drawn under
/// everyone, with no shadow, and nobody bumps into it.
class GroundDecal extends SpriteComponent {
  /// Under the players and props, which are sorted from
  /// Prioritized.topPriority up.
  static const _priority = 1;

  static const assets = [
    'objects/stones.png',
    'objects/skull.png',
    'objects/cracks.png',
  ];

  /// The image to load, or null when the sprite was given.
  final String? asset;

  GroundDecal(String this.asset, Vector2 position)
      : super(position: position, priority: _priority);

  /// A decal of a [sprite] already loaded, such as a broken prop's wreck.
  GroundDecal.of(Sprite sprite, Vector2 position)
      : asset = null,
        super(
          sprite: sprite,
          size: sprite.originalSize / 2,
          position: position,
          priority: _priority,
        );

  @override
  Future<void> onLoad() async {
    final asset = this.asset;
    if (asset != null) {
      sprite = await Sprite.load(asset);
      size = sprite!.originalSize / 2;
    }
    await super.onLoad();
  }
}
