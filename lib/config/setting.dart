import 'package:simple_western/config/common_object_asset.dart';

/// What the land around an arena looks like.
enum Setting {
  /// Open desert, with the mesas on the horizon and cacti, trees and rocks
  /// around the arena.
  desert(
    ground: 'backgrounds/ground.png',
    entry: (8, 312),
    plants: [CommonObjectAsset.bush, CommonObjectAsset.grass],
    plantCount: 6,
    outside: [
      CommonObjectAsset.cactus,
      CommonObjectAsset.bush,
      CommonObjectAsset.grass,
      CommonObjectAsset.tree,
      CommonObjectAsset.barrel,
      CommonObjectAsset.crates,
      CommonObjectAsset.rock,
    ],
  ),

  /// The main street of a town: packed dirt with wheel ruts, storefronts
  /// along the far side and barrels, crates and troughs around, with hardly
  /// a plant.
  town(
    ground: 'backgrounds/street.png',
    street: 'backgrounds/town.png',
    // Between the ruts: the street goes on past the walls, and the bandits
    // come along it.
    entry: (84, 236),
    plants: [CommonObjectAsset.grass],
    plantCount: 3,
    outside: [],
    // A horse tied by a lamp and a shed up the street, a house, a wagon and
    // some goods down it, so the way in stays open in the middle.
    frame: [
      (CommonObjectAsset.lamp, 14, 26),
      (CommonObjectAsset.rail, 60, 26),
      (CommonObjectAsset.horse, 56, 20),
      (CommonObjectAsset.trough, 116, 40),
      (CommonObjectAsset.shed, 196, -8),
      (CommonObjectAsset.lamp, 14, 236),
      (CommonObjectAsset.barrel, 8, 290),
      (CommonObjectAsset.house, 40, 244),
      (CommonObjectAsset.wagon, 150, 262),
      (CommonObjectAsset.crates, 228, 282),
    ],
  );

  const Setting({
    required this.ground,
    required this.entry,
    required this.plants,
    required this.plantCount,
    required this.outside,
    this.frame = const [],
    this.street,
  });

  /// The ground the arena is on, repeating down to the bottom of the
  /// screen: the desert's sand or the street's packed dirt.
  final String ground;

  /// Low plants scattered over the arena, and how many.
  final List<CommonObjectAsset> plants;
  final int plantCount;

  /// The rows, from top to bottom, where people come into the arena from
  /// past its side walls.
  final (double top, double bottom) entry;

  /// The props scattered at random outside the arena's walls, to frame it.
  final List<CommonObjectAsset> outside;

  /// Props placed by hand outside the side walls instead, the same on both
  /// sides: each kind, how far out from the wall and its top.
  final List<(CommonObjectAsset, double out, double y)> frame;

  /// What stands along the far side of the arena, in front of the horizon,
  /// if anything.
  final String? street;
}
