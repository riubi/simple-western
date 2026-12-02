import 'dart:math';

import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/railway.dart';

/// What the land around an arena looks like.
enum Setting {
  /// Open desert, with the mesas on the horizon and cacti, trees and rocks
  /// around the arena.
  desert(
    ground: 'backgrounds/ground.png',
    plants: [CommonObjectAsset.bush, CommonObjectAsset.grass],
    plantCount: 6,
    cover: [
      CommonObjectAsset.rock,
      CommonObjectAsset.tree,
      CommonObjectAsset.cactus,
      CommonObjectAsset.barrel,
      CommonObjectAsset.crates,
    ],
    powder: 1,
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

  /// A dry riverbed between red cliffs: rocks to hide behind, and the
  /// miners' crates and powder left about.
  canyon(
    ground: 'backgrounds/canyon-ground.png',
    street: 'backgrounds/canyon.png',
    plants: [CommonObjectAsset.bush, CommonObjectAsset.grass],
    plantCount: 4,
    cover: [
      CommonObjectAsset.rock,
      CommonObjectAsset.crates,
      CommonObjectAsset.barrel,
      CommonObjectAsset.cactus,
    ],
    powder: 2,
    outside: [
      CommonObjectAsset.rock,
      CommonObjectAsset.rock,
      CommonObjectAsset.cactus,
      CommonObjectAsset.bush,
      CommonObjectAsset.crates,
      CommonObjectAsset.barrel,
    ],
  ),

  /// The graveyard on the hill by the chapel: headstones bullets only chip
  /// and coffins stood on end, and crosses over the graves around.
  bootHill(
    ground: 'backgrounds/boot-hill-ground.png',
    street: 'backgrounds/boot-hill.png',
    plants: [CommonObjectAsset.grass],
    plantCount: 5,
    cover: [
      CommonObjectAsset.tombstone,
      CommonObjectAsset.rock,
      CommonObjectAsset.coffin,
    ],
    powder: 0,
    outside: [
      CommonObjectAsset.cross,
      CommonObjectAsset.cross,
      CommonObjectAsset.tombstone,
      CommonObjectAsset.grass,
      CommonObjectAsset.bush,
    ],
  ),

  /// A ranch's yard by the barn: hay bales, troughs and the well, and
  /// horses grazing past the walls.
  ranch(
    ground: 'backgrounds/ranch-ground.png',
    street: 'backgrounds/ranch.png',
    plants: [CommonObjectAsset.grass, CommonObjectAsset.bush],
    plantCount: 7,
    cover: [
      CommonObjectAsset.trough,
      CommonObjectAsset.well,
      CommonObjectAsset.hay,
      CommonObjectAsset.hay,
      CommonObjectAsset.crates,
      CommonObjectAsset.barrel,
    ],
    powder: 1,
    outside: [
      CommonObjectAsset.hay,
      CommonObjectAsset.horse,
      CommonObjectAsset.grass,
      CommonObjectAsset.barrel,
      CommonObjectAsset.trough,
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
    cover: [
      CommonObjectAsset.trough,
      CommonObjectAsset.well,
      CommonObjectAsset.crates,
      CommonObjectAsset.barrel,
    ],
    powder: 2,
    // The bandits come in past the walls: no cover there to block them.
    wallRoom: 100,
    lamp: CommonObjectAsset.lamp,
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
  ),

  /// A railroad station out on the plain: the depot, the water tower and
  /// the freight shed along the far side, freight and baggage about, and
  /// the railroad across the middle of the arena, where now and then a
  /// train comes through.
  station(
    ground: 'backgrounds/station-ground.png',
    street: 'backgrounds/station.png',
    plants: [CommonObjectAsset.grass],
    plantCount: 3,
    cover: [
      CommonObjectAsset.crates,
      CommonObjectAsset.crates,
      CommonObjectAsset.barrel,
      CommonObjectAsset.trough,
      CommonObjectAsset.rock,
    ],
    powder: 1,
    railway: Railway.railroad,
    lamp: CommonObjectAsset.lamp,
    outside: [],
    // Lamps and freight up and down the line, a horse tied to wait for the
    // train, the rails between them left clear.
    frame: [
      (CommonObjectAsset.lamp, 14, 40),
      (CommonObjectAsset.crates, 52, 62),
      (CommonObjectAsset.barrel, 100, 46),
      (CommonObjectAsset.lamp, 14, 236),
      (CommonObjectAsset.rail, 60, 256),
      (CommonObjectAsset.horse, 56, 250),
      (CommonObjectAsset.wagon, 150, 254),
      (CommonObjectAsset.crates, 236, 64),
    ],
  ),

  /// A saloon, inside: the bar along the back wall under the balcony,
  /// tables about the plank floor with bottles on them that bullets
  /// shatter, tables knocked on their side, iron stoves and pianos for
  /// cover, and past the side walls a tall mirror and a cabinet of bottles,
  /// for the stray bullets.
  saloon(
    ground: 'backgrounds/saloon-ground.png',
    street: 'backgrounds/saloon.png',
    indoors: true,
    plants: [CommonObjectAsset.table],
    plantCount: 4,
    cover: [
      CommonObjectAsset.upturnedTable,
      CommonObjectAsset.upturnedTable,
      CommonObjectAsset.piano,
      CommonObjectAsset.stove,
      CommonObjectAsset.barrel,
      CommonObjectAsset.crates,
    ],
    powder: 0,
    outside: [],
    // The mirror and the cabinet by the wall, where stray shots fly, with
    // lanterns between them and a table a little further off.
    frame: [
      (CommonObjectAsset.lantern, 10, 14),
      (CommonObjectAsset.mirror, 16, 64),
      (CommonObjectAsset.lantern, 10, 140),
      (CommonObjectAsset.table, 70, 150),
      (CommonObjectAsset.cabinet, 14, 196),
      (CommonObjectAsset.lantern, 10, 262),
    ],
  );

  const Setting({
    required this.ground,
    this.entry = (8, 312),
    required this.plants,
    required this.plantCount,
    required this.cover,
    required this.powder,
    required this.outside,
    this.wallRoom = 40,
    this.frame = const [],
    this.street,
    this.railway,
    this.lamp = CommonObjectAsset.lantern,
    this.indoors = false,
  });

  /// Where duels are fought, picked at random; survival holds the town.
  static Setting any(Random random) => values[random.nextInt(values.length)];

  /// The ground the arena is on, repeating down to the bottom of the
  /// screen: the desert's sand or the street's packed dirt.
  final String ground;

  /// The cover the arena's maps are made of, both what bullets only chip
  /// and what they break; a kind given twice turns up twice as often.
  final List<CommonObjectAsset> cover;

  /// How many powder barrels each side gets at most.
  final int powder;

  /// Every kind of cover the arena's maps may have, powder barrels too.
  Set<CommonObjectAsset> get coverKinds =>
      {...cover, if (powder > 0) CommonObjectAsset.powderBarrel};

  /// How far the cover keeps from the side walls.
  final double wallRoom;

  /// Low plants scattered over the arena, and how many.
  final List<CommonObjectAsset> plants;
  final int plantCount;

  /// The rows, from top to bottom, where people come into the arena from
  /// past its side walls.
  final (double top, double bottom) entry;

  /// The props scattered at random outside the arena's walls, to frame it.
  /// A horse there grazes, and runs off when frightened.
  final List<CommonObjectAsset> outside;

  /// Props placed by hand outside the side walls instead, the same on both
  /// sides: each kind, how far out from the wall and its top.
  final List<(CommonObjectAsset, double out, double y)> frame;

  /// What stands along the far side of the arena, in front of the horizon,
  /// if anything; indoors, the far wall, in place of the sky.
  final String? street;

  /// Whether the arena is inside, under a roof: no sky, no wind, no crows
  /// and no stones on the floor.
  final bool indoors;

  /// The rails laid over the arena, if any, and so what runs on them.
  final Railway? railway;

  /// The lamps lit about the arena at night: street lamps in town and at
  /// the station, or else lanterns on posts.
  final CommonObjectAsset lamp;
}
