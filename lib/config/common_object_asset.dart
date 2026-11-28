import 'dart:math';
import 'dart:ui';

enum CommonObjectAsset {
  cactus(
    asset: 'objects/cactus.png',
    hitbox: (24, 27),
    isCover: true,
    chipColor: Color(0xFF799A28),
  ),
  bush(
    asset: 'objects/bush.png',
    hitbox: (24, 11),
    isCover: false,
    chipColor: Color(0xFF799A28),
  ),
  grass(
    asset: 'objects/grass.png',
    hitbox: (24, 14),
    isCover: false,
    chipColor: Color(0xFF799A28),
  ),
  tree(
    asset: 'objects/tree.png',
    hitbox: (22, 46),
    isCover: true,
    chipColor: Color(0xFFB06E22),
  );

  const CommonObjectAsset({
    required this.asset,
    required this.hitbox,
    required this.isCover,
    required this.chipColor,
  });

  final String asset;

  /// The footprint on the ground: what stops players, and bullets too when
  /// the prop is cover.
  final (double x, double y) hitbox;

  /// Whether the prop stops players and bullets. Low plants don't: they are
  /// only drawn on the ground.
  final bool isCover;

  /// Colour of the bits a bullet knocks off it.
  final Color chipColor;

  static List<CommonObjectAsset> get covers => [
        for (final asset in values)
          if (asset.isCover) asset
      ];

  static List<CommonObjectAsset> get plants => [
        for (final asset in values)
          if (!asset.isCover) asset
      ];

  static CommonObjectAsset randomOf(
          List<CommonObjectAsset> assets, Random random) =>
      assets[random.nextInt(assets.length)];
}
