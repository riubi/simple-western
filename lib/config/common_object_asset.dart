import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';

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
    ricochets: true,
  ),
  trough(
    asset: 'objects/trough.png',
    hitbox: (34, 20),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFF847460),
    ricochets: true,
  ),
  well(
    asset: 'objects/well.png',
    hitbox: (30, 40),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFF847460),
    ricochets: true,
  ),

  // Boot Hill's cover: headstones bullets only chip, and coffins stood on
  // end that they break.
  tombstone(
    asset: 'objects/tombstone.png',
    hitbox: (20, 22),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFFA8977E),
    ricochets: true,
  ),
  coffin(
    asset: 'objects/coffin.png',
    hitbox: (16, 28),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFFB06E22),
    maxHp: 4,
  ),
  // A ranch's bale of hay.
  hay(
    asset: 'objects/hay.png',
    hitbox: (28, 18),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFFE8C872),
    maxHp: 4,
  ),

  // A saloon's cover: tables knocked on their side, which bullets break,
  // iron stoves, which they glance off, and upright pianos, too heavy to
  // break, whose keys jangle at each bullet.
  upturnedTable(
    asset: 'objects/upturned-table.png',
    hitbox: (34, 24),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFFC98A3E),
    maxHp: 4,
  ),
  stove(
    asset: 'objects/stove.png',
    hitbox: (20, 22),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFF3E3634),
    ricochets: true,
    isIron: true,
  ),
  piano(
    asset: 'objects/piano.png',
    hitbox: (36, 22),
    isSolid: true,
    isCover: true,
    chipColor: Color(0xFF5A3828),
    struckSound: Sound.piano,
  ),
  // A table standing in a saloon, bottles on it: bullets fly over it.
  table(
    asset: 'objects/table.png',
    hitbox: (30, 14),
    isSolid: true,
    isCover: false,
    chipColor: Color(0xFFC98A3E),
  ),

  // What stands outside the arena, only to be seen: a wooden cross over a
  // grave, and along the town's street:
  cross(
    asset: 'objects/cross.png',
    hitbox: (14, 18),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFFB06E22),
  ),
  lamp(
    asset: 'objects/lamp.png',
    hitbox: (10, 44),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFF3E3634),
  ),

  // At night, a lantern hung from a post's arm, where there are no street
  // lamps.
  lantern(
    asset: 'objects/lantern.png',
    hitbox: (12, 40),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFFB06E22),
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
  ),

  // Past a saloon's side walls, where only stray bullets reach: a tall
  // mirror and a cabinet of bottles.
  mirror(
    asset: 'objects/mirror.png',
    hitbox: (28, 60),
    isSolid: false,
    isCover: false,
    chipColor: Color(0xFFC9963E),
  ),
  cabinet(
    asset: 'objects/cabinet.png',
    hitbox: (44, 62),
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
    this.ricochets = false,
    this.isIron = false,
    this.struckSound,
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

  /// Whether the prop is stone or iron, which a bullet may glance off and
  /// fly on from.
  final bool ricochets;

  /// Whether the prop is iron, which bullets strike sparks off.
  final bool isIron;

  /// What the prop sounds like as a bullet strikes it, if anything of its
  /// own: a piano's keys jangle.
  final Sound? struckSound;

  bool get isBreakable => maxHp != null;

  /// Where the prop stands on the ground with its top-left corner at
  /// [topLeft].
  Rect footprintAt(Vector2 topLeft) =>
      Rect.fromLTWH(topLeft.x, topLeft.y, hitbox.$1, hitbox.$2);

  /// The prop battered by bullets, as big as [asset].
  String get damagedAsset => asset.replaceFirst('.png', '-hit.png');

  /// What is left of the prop once it breaks, lying flat on the ground.
  String get wreckAsset => asset.replaceFirst('.png', '-wreck.png');

  /// A lamp shot out, its glass broken and dark, as big as [asset].
  String get outAsset => asset.replaceFirst('.png', '-out.png');

  /// A mirror shot, its glass gone, as big as [asset].
  String get brokenAsset => asset.replaceFirst('.png', '-broken.png');

  static CommonObjectAsset randomOf(
          List<CommonObjectAsset> assets, Random random) =>
      assets[random.nextInt(assets.length)];
}
