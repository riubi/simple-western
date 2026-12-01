import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/weapon.dart';
import 'package:simple_western/object/breakable_object.dart';

import '../png.dart';

void main() {
  const images = 'assets/images';

  test('wood and cactus break, trees, rocks and plants do not', () {
    expect(
      [
        for (final asset in CommonObjectAsset.values)
          if (asset.isBreakable) asset
      ],
      [
        CommonObjectAsset.cactus,
        CommonObjectAsset.barrel,
        CommonObjectAsset.powderBarrel,
        CommonObjectAsset.crates,
      ],
    );
  });

  test("only cover breaks, and a revolver's clip is enough to break any of it",
      () {
    for (final asset in CommonObjectAsset.values.where((a) => a.isBreakable)) {
      expect(asset.isCover, isTrue, reason: '$asset');
      expect(asset.maxHp, inInclusiveRange(2, Weapon.revolver.clipSize),
          reason: '$asset');
    }
  });

  test('only powder barrels blow up, and only as they break', () {
    expect(
      [
        for (final asset in CommonObjectAsset.values)
          if (asset.explodes) asset
      ],
      [CommonObjectAsset.powderBarrel],
    );
    for (final asset in CommonObjectAsset.values.where((a) => a.explodes)) {
      expect(asset.isBreakable, isTrue, reason: '$asset');
    }
    expect(File('$images/objects/scorch.png').existsSync(), isTrue);
  });

  test('every prop has its image', () {
    for (final asset in CommonObjectAsset.values) {
      expect(File('$images/${asset.asset}').existsSync(), isTrue,
          reason: '$asset');
    }
  });

  test('a battered prop takes the place of the whole one', () {
    for (final asset in CommonObjectAsset.values.where((a) => a.isBreakable)) {
      expect(pngSize('$images/${asset.damagedAsset}'),
          pngSize('$images/${asset.asset}'),
          reason: '$asset');
      expect(File('$images/${asset.wreckAsset}').existsSync(), isTrue,
          reason: '$asset');
    }
  });

  test('a prop looks battered once a third of its hits have landed', () {
    bool battered(int hp, int maxHp) => BreakableObject.looksDamaged(hp, maxHp);

    // A barrel after the first of three bullets.
    expect(battered(3, 3), isFalse);
    expect(battered(2, 3), isTrue);
    // A cactus and crates after the second.
    expect(battered(3, 4), isFalse);
    expect(battered(2, 4), isTrue);
    expect(battered(4, 5), isFalse);
    expect(battered(3, 5), isTrue);
  });
}
