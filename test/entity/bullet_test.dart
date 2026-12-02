import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/ironclad.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/object/common_object.dart';

void main() {
  const player = Rect.fromLTWH(300, 100, 21, 27);
  const cover = Rect.fromLTWH(250, 100, 24, 27);

  Rect path(double from, double to, {double y = 110}) =>
      Rect.fromLTRB(from, y, to, y + 3);

  test('hits a player crossed between two frames', () {
    expect(Bullet.firstHit([player], path(290, 304), 1), 0);
  });

  test('still hits after a long frame that flew past the player', () {
    // 120ms at 800 per second: the bullet ends up well behind the player.
    expect(Bullet.firstHit([player], path(240, 336), 1), 0);
  });

  test('misses a player off its line', () {
    expect(Bullet.firstHit([player], path(290, 336, y: 140), 1), isNull);
  });

  test('stops at the cover in front of a player', () {
    expect(Bullet.firstHit([player, cover], path(240, 336), 1), 1);
  });

  test('flying left, stops at what is furthest right', () {
    expect(Bullet.firstHit([player, cover], path(240, 336), -1), 0);
  });

  test('a stray pellet is drawn among what stands on the ground it is over',
      () {
    final pellet = Bullet(1,
        shooter: PositionComponent(), groundY: 100, distance: 300, drift: .14);
    expect(pellet.priority, Prioritized.topPriority + 101);

    // 100 across at 800 a second, 14 down.
    pellet.update(.125);
    expect(pellet.priority, Prioritized.topPriority + 115);
  });

  group('ricochet', () {
    const rock = Rect.fromLTWH(400, 100, 30, 24);

    ({double drift, double distance})? bounce(int luck,
            {double at = 105, double left = 300}) =>
        Bullet.ricochet(Random(luck), struck: rock, at: at, distanceLeft: left);

    test('glances off stone and iron only', () {
      expect(
          Bullet.glancesOff(
              CommonObject(Vector2.zero(), CommonObjectAsset.rock)),
          isTrue);
      expect(
          Bullet.glancesOff(
              CommonObject(Vector2.zero(), CommonObjectAsset.tombstone)),
          isTrue);
      expect(
          Bullet.glancesOff(
              CommonObject(Vector2.zero(), CommonObjectAsset.tree)),
          isFalse);
      expect(
          Bullet.glancesOff(
              CommonObject(Vector2.zero(), CommonObjectAsset.barrel)),
          isFalse);
      expect(Bullet.glancesOff(_Iron()), isTrue);
      expect(Bullet.glancesOff(PositionComponent()), isFalse);
    });

    test('rolls the same for the same luck, as on every screen', () {
      for (var luck = 0; luck < 20; luck++) {
        expect(bounce(luck), bounce(luck));
      }
    });

    test('glances off about half the time', () {
      final glanced = [
        for (var luck = 0; luck < 400; luck++)
          if (bounce(luck) != null) luck
      ];
      expect(glanced.length, inInclusiveRange(150, 250));
    });

    test('flies off away from the middle of what it struck, and not far', () {
      for (var luck = 0; luck < 100; luck++) {
        final high = bounce(luck, at: 104);
        final low = bounce(luck, at: 120);
        if (high == null || low == null) {
          continue;
        }
        expect(high.drift, lessThan(0));
        expect(low.drift, greaterThan(0));
        expect(high.distance, 150);
      }
      for (var luck = 0; luck < 100; luck++) {
        expect(
            bounce(luck, left: 1000)?.distance ?? 180, lessThanOrEqualTo(180));
        expect(bounce(luck, left: 60), isNull);
      }
    });
  });
}

class _Iron extends PositionComponent with Ironclad {}
