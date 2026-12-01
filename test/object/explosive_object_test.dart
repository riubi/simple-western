import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/object/explosive_object.dart';

void main() {
  const radius = ExplosiveObject.blastRadius;

  test('a blast hurts less the farther it reaches, and not past its edge', () {
    var last = ExplosiveObject.blastDamage(0);
    for (var distance = 0.0; distance <= radius; distance++) {
      final damage = ExplosiveObject.blastDamage(distance);
      expect(damage, inInclusiveRange(1, last), reason: '$distance');
      last = damage;
    }
    expect(ExplosiveObject.blastDamage(radius + .1), 0);
    expect(ExplosiveObject.blastDamage(radius * 3), 0);
  });

  test('a fighter at full health lives through a blast right by it', () {
    final fighter = Player(KeyBindingSet.none(),
        PlayerAnimationSet.of(Fighter.drifter, team: Team.left));
    expect(ExplosiveObject.blastDamage(0), lessThan(fighter.maxHp));
  });

  test('a blast reaches the nearest edge of what it hits', () {
    const rect = Rect.fromLTWH(10, 10, 20, 20);
    expect(rect.distanceTo(const Offset(15, 15)), 0);
    expect(rect.distanceTo(const Offset(0, 20)), 10);
    expect(rect.distanceTo(const Offset(33, 34)), 5);
  });
}
