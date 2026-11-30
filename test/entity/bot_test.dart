import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/weapon.dart';
import 'package:simple_western/entity/bot.dart';

void main() {
  const barrel = Rect.fromLTWH(100, 100, 18, 24);

  group('steps aside', () {
    test('up past what it pushes against when it is nearer the top', () {
      expect(
        Bot.detourAround(const Rect.fromLTWH(79, 90, 21, 27), barrel,
            pushingAcross: true, random: Random(0)),
        ObjectState.up,
      );
    });

    test('down when it is nearer the bottom', () {
      expect(
        Bot.detourAround(const Rect.fromLTWH(79, 110, 21, 27), barrel,
            pushingAcross: true, random: Random(0)),
        ObjectState.down,
      );
    });

    test('sideways when it pushes up or down', () {
      expect(
        Bot.detourAround(const Rect.fromLTWH(85, 124, 21, 27), barrel,
            pushingAcross: false, random: Random(0)),
        ObjectState.left,
      );
      expect(
        Bot.detourAround(const Rect.fromLTWH(105, 124, 21, 27), barrel,
            pushingAcross: false, random: Random(0)),
        ObjectState.right,
      );
    });

    test('either way when level with what it pushes against', () {
      // Two bots pushing into each other head on don't always slip the
      // same way.
      final ways = {
        for (var seed = 0; seed < 20; seed++)
          Bot.detourAround(const Rect.fromLTWH(79, 98, 21, 27),
              const Rect.fromLTWH(100, 98, 21, 27),
              pushingAcross: true, random: Random(seed)),
      };
      expect(ways, {ObjectState.up, ObjectState.down});
    });

    test('across the push against a wall', () {
      for (var seed = 0; seed < 10; seed++) {
        expect(
          Bot.detourAround(const Rect.fromLTWH(0, 50, 21, 27), null,
              pushingAcross: true, random: Random(seed)),
          anyOf(ObjectState.up, ObjectState.down),
        );
      }
    });
  });

  test('goes for another enemy only when it is clearly nearer', () {
    expect(Bot.prefers(30, targetDistance: 400), isTrue);
    expect(Bot.prefers(390, targetDistance: 400), isFalse);
    expect(Bot.prefers(400, targetDistance: 400), isFalse);
  });

  test('is past an obstacle once clear of it along the push', () {
    expect(
        Bot.isPast(
            const Rect.fromLTWH(110, 60, 21, 27), barrel, ObjectState.right),
        isFalse);
    expect(
        Bot.isPast(
            const Rect.fromLTWH(118, 60, 21, 27), barrel, ObjectState.right),
        isTrue);
    expect(
        Bot.isPast(
            const Rect.fromLTWH(79, 60, 21, 27), barrel, ObjectState.left),
        isTrue);
    expect(
        Bot.isPast(
            const Rect.fromLTWH(100, 80, 21, 27), barrel, ObjectState.up),
        isFalse);
    expect(
        Bot.isPast(
            const Rect.fromLTWH(100, 73, 21, 27), barrel, ObjectState.up),
        isTrue);
  });

  group('a shot fired across to the right', () {
    const from = Offset(0, 100);
    const to = 200.0;

    test('crosses a friend on its line', () {
      const friend = Rect.fromLTWH(100, 90, 21, 32);
      expect(
          Bot.shotCrosses(friend, from, to, Weapon.revolver.pellets), isTrue);
    });

    test("misses a friend off a revolver's line but not off a shotgun's", () {
      // The friend's head is below the line, where a pellet strays down.
      const friend = Rect.fromLTWH(100, 105, 21, 32);
      expect(
          Bot.shotCrosses(friend, from, to, Weapon.revolver.pellets), isFalse);
      expect(Bot.shotCrosses(friend, from, to, Weapon.shotgun.pellets), isTrue);
    });

    test('misses a friend past its end or behind the shooter', () {
      const past = Rect.fromLTWH(210, 90, 21, 32);
      const behind = Rect.fromLTWH(-40, 90, 21, 32);
      for (final friend in [past, behind]) {
        expect(
            Bot.shotCrosses(friend, from, to, Weapon.shotgun.pellets), isFalse);
      }
    });
  });

  group('holds the keys', () {
    test('until a revolver shot leaves and a revolver is full', () {
      expect(Bot.shootingTime(Weapon.revolver), closeTo(.35, 1e-9));
      expect(Bot.reloadingTime(Weapon.revolver), closeTo(.95, 1e-9));
    });

    test('longer for a shotgun shot, shorter for its two shells', () {
      expect(Bot.shootingTime(Weapon.shotgun),
          greaterThan(Bot.shootingTime(Weapon.revolver)));
      expect(Bot.reloadingTime(Weapon.shotgun),
          lessThan(Bot.reloadingTime(Weapon.revolver)));
    });
  });
}
