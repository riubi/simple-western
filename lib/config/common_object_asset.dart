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
  powderBarrel(
    asset: 'objects/powder-barrel.png',
    hitbox: (18, 24),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFFB82E24),
    maxHp: 2,
    explodes: true,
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
  ),
  trough(
    asset: 'objects/trough.png',
    hitbox: (34, 20),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFF847460),
  ),
  well(
    asset: 'objects/well.png',
    hitbox: (30, 40),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFF847460),
  ),

  // What stands along the town's street outside the arena, only to be seen.
  lamp(
    asset: 'objects/lamp.png',
    hitbox: (10, 44),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFF3E3634),
  ),
  rail(
    asset: 'objects/rail.png',
    hitbox: (40, 16),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFFB06E22),
  ),
  horse(
    asset: 'objects/horse.png',
    hitbox: (44, 32),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFF8A4E2A),
  ),
  wagon(
    asset: 'objects/wagon.png',
    hitbox: (64, 44),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFFB06E22),
  ),
  house(
    asset: 'objects/house.png',
    hitbox: (88, 76),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFFB06E22),
  ),
  shed(
    asset: 'objects/shed.png',
    hitbox: (64, 60),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFFB06E22),
  );

  const CommonObjectAsset({
    required this.asset,
    required this.hitbox,
    required this.isSolid,
    required this.isCover,
    required this.chipColor,
    this.maxHp,
    this.explodes = false,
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
  /// cactus break; trees and stone stand whatever hits them.
  final int? maxHp;

  /// Whether the prop is full of powder and blows up as it breaks, hurting
  /// whoever stands near.
  final bool explodes;

  bool get isBreakable => maxHp != null;

  /// The prop battered by bullets, as big as [asset].
  String get damagedAsset => asset.replaceFirst('.png', '-hit.png');

  /// What is left of the prop once it breaks, lying flat on the ground.
  String get wreckAsset => asset.replaceFirst('.png', '-wreck.png');

  static CommonObjectAsset randomOf(
          List<CommonObjectAsset> assets, Random random) =>
      assets[random.nextInt(assets.length)];
}
