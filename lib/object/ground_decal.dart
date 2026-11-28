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

  final String asset;

  GroundDecal(this.asset, Vector2 position)
      : super(position: position, priority: _priority);

  @override
  Future<void> onLoad() async {
    sprite = await Sprite.load(asset);
    size = sprite!.originalSize / 2;
    await super.onLoad();
  }
}
