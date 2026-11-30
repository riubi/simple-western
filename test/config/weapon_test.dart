import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/config/weapon.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/entity/player.dart';

Player _fighter() => Player(
    KeyBindingSet.none(),
    PlayerAnimationSet.of(Fighter.drifter,
        team: Team.left, weapon: Weapon.shotgun));

/// The pellets of a shotgun blast, fired facing right, that meet the figure
/// of a fighter in line [gap] ahead of the muzzle.
int _pelletsHitting(double gap) {
  final muzzle = Weapon.shotgun.muzzle;
  final target = _fighter()
    ..position = Vector2(Player.standingSize.x / 2 + muzzle.reach + gap, 0);
  return Weapon.shotgun.pellets.where((drift) {
    final y = muzzle.height + drift * gap;
    return target.body.overlaps(Rect.fromLTRB(
        target.body.left,
        y - Bullet.thickness / 2,
        target.body.left + 1,
        y + Bullet.thickness / 2));
  }).length;
}

void main() {
  test('a revolver fires one bullet straight across', () {
    expect(Weapon.revolver.pellets, [0]);
  });

  test("a shotgun's pellets fan out evenly up and down", () {
    final pellets = Weapon.shotgun.pellets;
    expect(pellets.length, greaterThan(1));
    expect(
        pellets.fold<double>(0, (sum, drift) => sum + drift), closeTo(0, 1e-9));
    expect(pellets, orderedEquals([...pellets]..sort()));
  });

  test('a shotgun carries less far and holds fewer rounds', () {
    expect(Weapon.shotgun.range.least, lessThan(Weapon.revolver.range.least));
    expect(Weapon.shotgun.clipSize, lessThan(Weapon.revolver.clipSize));
  });

  group('a shotgun blast at a fighter in line', () {
    test('takes half of its hit points close up, so two kill', () {
      // Each pellet takes a hit point.
      expect(_pelletsHitting(0) * 2, _fighter().maxHp);
      expect(_pelletsHitting(60), _pelletsHitting(0));
    });

    test('lands only its middle pellet a little further', () {
      expect(_pelletsHitting(Weapon.shotgun.range.least - 20), 1);
    });

    test('lands everything from where a bot fires it', () {
      // A bot stands its reach off, measured between the fighters' corners.
      final gap = Weapon.shotgun.reach - Weapon.shotgun.muzzle.reach;
      expect(_pelletsHitting(gap), Weapon.shotgun.pellets.length);
    });
  });

  for (final weapon in Weapon.values) {
    test("the ${weapon.name}'s shot flies as far on every screen", () {
      List<double> distances(int seed) {
        final random = Random(seed);
        return [for (final _ in weapon.pellets) weapon.rollDistance(random)];
      }

      expect(distances(7), distances(7));
      for (final distance in distances(7)) {
        expect(
            distance,
            inInclusiveRange(
                weapon.range.least, weapon.range.least + weapon.range.extra));
      }
    });

    test('a bot with the ${weapon.name} shoots from inside its range', () {
      expect(weapon.reach, lessThanOrEqualTo(weapon.range.least));
    });
  }
}
