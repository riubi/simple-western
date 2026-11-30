import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/entity/bullet.dart';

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
}
