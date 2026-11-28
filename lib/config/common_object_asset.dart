import 'dart:math';
import 'dart:ui';

enum CommonObjectAsset {
  cactus(
    asset: 'objects/cactus.png',
    hitbox: (24, 27),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFF799A28),
    maxHp: 4,
  ),
  bush(
    asset: 'objects/bush.png',
    hitbox: (24, 11),
    isSolid: true,
    isCover: false,
    chipColor: Color(0xFF799A28),
  ),
  grass(
    asset: 'objects/grass.png',
    hitbox: (24, 14),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFF799A28),
  ),
  tree(
    asset: 'objects/tree.png',
    hitbox: (22, 46),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFFB06E22),
  ),
  barrel(
    asset: 'objects/barrel.png',
    hitbox: (18, 24),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFFB06E22),
    maxHp: 3,
  ),
  crates(
    asset: 'objects/crates.png',
    hitbox: (26, 27),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFFC98A3E),
    maxHp: 5,
  ),
  rock(
    asset: 'objects/rock.png',
    hitbox: (30, 24),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFF847460),
  );

  const CommonObjectAsset({
    required this.asset,
    required this.hitbox,
    required this.isSolid,
    required this.isCover,
    required this.chipColor,
    this.maxHp,
  });

  final String asset;

  /// The footprint on the ground: what stops players when the prop is
  /// solid, and bullets too when it is cover.
  final (double x, double y) hitbox;

  /// Whether players can't walk through the prop. Grass is only drawn on
  /// the ground.
  final bool isSolid;

  /// Whether the prop stops bullets. Bushes are low, so bullets fly over
  /// them.
  final bool isCover;

  /// Colour of the bits a bullet knocks off it.
  final Color chipColor;

  /// How many bullets break the prop, or null when they can't. Wood and
  /// cactus break; trees and rocks stand whatever hits them.
  final int? maxHp;

  bool get isBreakable => maxHp != null;

  /// The prop battered by bullets, as big as [asset].
  String get damagedAsset => asset.replaceFirst('.png', '-hit.png');

  /// What is left of the prop once it breaks, lying flat on the ground.
  String get wreckAsset => asset.replaceFirst('.png', '-wreck.png');

  static List<CommonObjectAsset> get plants => [
        for (final asset in values)
          if (!asset.isCover) asset
      ];

  static CommonObjectAsset randomOf(
          List<CommonObjectAsset> assets, Random random) =>
      assets[random.nextInt(assets.length)];
}
