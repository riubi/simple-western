import 'dart:math';

import 'package:flame/components.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/setting.dart';

/// A hand-made arena: the cover on its left half, which is mirrored onto the
/// right half, and the cover on the middle line, which mirrors onto itself.
/// Both teams get the same cover, so neither side is better off.
class BattleMap {
  /// Each piece of cover on the left half and its top-left corner.
  final List<(CommonObjectAsset, double x, double y)> half;

  /// Each piece of cover on the middle line and the y of its top.
  final List<(CommonObjectAsset, double y)> middle;

  final Setting setting;

  const BattleMap({
    required this.half,
    required this.middle,
    this.setting = Setting.desert,
  });

  /// One of [all], picked at random.
  static BattleMap any(Random random) => all[random.nextInt(all.length)];

  /// The town's main street, where the bandits come for the players in
  /// waves. A stone well in the middle and troughs stand whatever hits them;
  /// crates break and powder barrels blow up, the pair on each side one
  /// after the other, so the street gets barer wave by wave.
  static const town = BattleMap(
    setting: Setting.town,
    half: [
      (CommonObjectAsset.trough, 130, 60),
      (CommonObjectAsset.barrel, 330, 60),
      (CommonObjectAsset.crates, 100, 190),
      (CommonObjectAsset.trough, 300, 220),
      (CommonObjectAsset.powderBarrel, 190, 270),
      (CommonObjectAsset.powderBarrel, 150, 280),
    ],
    middle: [
      (CommonObjectAsset.well, 120),
      (CommonObjectAsset.crates, 250),
    ],
  );

  /// The maps the arena picks from, made for an arena 800 by 320. Each
  /// keeps the cover away from where the teams start and leaves a way
  /// around every piece.
  static const all = [
    // Crossfire: a barrel covers each team's first row and a rock the
    // second, so a fight starts with stepping out. A powder barrel in the
    // middle goes up at the first stray shot.
    BattleMap(half: [
      (CommonObjectAsset.crates, 150, 40),
      (CommonObjectAsset.barrel, 310, 90),
      (CommonObjectAsset.tree, 90, 160),
      (CommonObjectAsset.barrel, 200, 250),
      (CommonObjectAsset.crates, 330, 210),
    ], middle: [
      (CommonObjectAsset.rock, 130),
      (CommonObjectAsset.powderBarrel, 280),
    ]),
    // Open ground: the starting rows face each other, and the cover is in
    // the corners and on the way down.
    BattleMap(half: [
      (CommonObjectAsset.rock, 130, 60),
      (CommonObjectAsset.cactus, 300, 60),
      (CommonObjectAsset.rock, 60, 220),
      (CommonObjectAsset.cactus, 250, 200),
      (CommonObjectAsset.tree, 330, 250),
    ], middle: [
      (CommonObjectAsset.rock, 100),
      (CommonObjectAsset.cactus, 200),
    ]),
    // The grove: trees hide the back rows, and a lone tree in the middle
    // splits the field.
    BattleMap(half: [
      (CommonObjectAsset.tree, 140, 30),
      (CommonObjectAsset.powderBarrel, 330, 40),
      (CommonObjectAsset.tree, 40, 120),
      (CommonObjectAsset.cactus, 320, 140),
      (CommonObjectAsset.crates, 170, 230),
    ], middle: [
      (CommonObjectAsset.tree, 60),
      (CommonObjectAsset.crates, 250),
    ]),
  ];

  /// Kinds and top-left corners of all the cover in an arena [width] wide.
  List<(CommonObjectAsset, Vector2)> layout(double width) => [
        for (final (kind, x, y) in half) ...[
          (kind, Vector2(x, y)),
          (kind, Vector2(width - x - kind.hitbox.$1, y)),
        ],
        for (final (kind, y) in middle)
          (kind, Vector2(width / 2 - kind.hitbox.$1 / 2, y)),
      ];
}
