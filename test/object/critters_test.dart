// The game is set going here the way a game widget would set it going.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/object/crow.dart';

import '../png.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the crow's sheet holds a frame for every pose", () {
    final (width, height) = pngSize('assets/images/objects/crow.png');
    expect(width, Crow.frameSize.x * Crow.poses);
    expect(height, Crow.frameSize.y);
  });

  test('the tumbleweed turns in four square frames', () {
    expect(pngSize('assets/images/objects/tumbleweed.png'), (60, 15));
  });

  group('a crow', () {
    late FlameGame game;
    late PositionComponent arena;

    setUp(() async {
      game = FlameGame();
      game.onGameResize(Vector2(800, 600));
      await game.load();
      game.mount();
      arena = PositionComponent(size: Vector2(560, 300));
      await game.world.add(arena);
      await game.ready();
    });

    Future<void> run(double seconds) async {
      for (var time = 0.0; time < seconds; time += 1 / 60) {
        game.update(1 / 60);
      }
      await game.ready();
    }

    test('gliding in comes down on its spot, and flies off when startled',
        () async {
      final spot = Vector2(200, 150);
      final crow = Crow.landing(spot, fromLeft: true, random: Random(1));
      await arena.add(crow);
      await game.ready();
      expect(crow.position.x, lessThan(spot.x));

      await run(4);
      expect(crow.position, spot);

      crow.startle(Vector2(150, 150));
      await run(.5);
      expect(crow.position.x, greaterThan(spot.x));

      await run(10);
      expect(crow.isMounted, isFalse);
    });

    test('sitting hops about near where it sat down, inside the arena',
        () async {
      for (final x in [20.0, 280.0, 540.0]) {
        final crow = Crow(Vector2(x, 150),
            facesLeft: x < arena.size.x / 2, random: Random(2));
        await arena.add(crow);
        await game.ready();

        var moved = false;
        for (var i = 0; i < 60; i++) {
          await run(1);
          moved |= crow.position.x != x;
          expect(crow.position.x, inInclusiveRange(x - 10, x + 10));
          expect(crow.position.x, inInclusiveRange(0, arena.size.x));
          expect(crow.position.y, 150);
        }
        expect(moved, isTrue);
        expect(crow.isMounted, isTrue);
        crow.removeFromParent();
      }
    });
  });
}
