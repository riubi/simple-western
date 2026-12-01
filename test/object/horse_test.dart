// The game is set going here the way a game widget would set it going.
// ignore_for_file: invalid_use_of_internal_member

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/object/horse.dart';

import '../png.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the horse's sheet holds every pose facing left, and again right", () {
    final (width, height) = pngSize('assets/images/objects/horse.png');
    expect(width, Horse.frameSize.x * Horse.poses);
    expect(height, Horse.frameSize.y * 2);
  });

  group('a horse', () {
    late FlameGame game;
    late PositionComponent street;

    setUp(() async {
      game = FlameGame();
      game.onGameResize(Vector2(800, 600));
      await game.load();
      game.mount();
      street = PositionComponent(size: Vector2(800, 320));
      await game.world.add(street);
      await game.ready();
    });

    Future<void> run(double seconds) async {
      for (var time = 0.0; time < seconds; time += 1 / 60) {
        game.update(1 / 60);
      }
      await game.ready();
    }

    for (final runsLeft in [true, false]) {
      test(
          'bolts ${runsLeft ? 'left' : 'right'}, away from the arena, '
          'and comes back to where it was tied', () async {
        final horse =
            Horse(Vector2(runsLeft ? -100 : 900, 20), runsLeft: runsLeft);
        await street.add(horse);
        await game.ready();
        final home = horse.position.clone();
        expect(horse.isTied, isTrue);

        horse.bolt();
        await run(.3);
        // Rearing first, on the spot.
        expect(horse.position, home);

        await run(1);
        expect(horse.position.x - home.x,
            runsLeft ? lessThan(-50) : greaterThan(50));
        expect(horse.isVisible, isTrue);

        await run(5);
        expect(horse.isGone, isTrue);
        expect(horse.isVisible, isFalse);

        // Gone, it stays gone until the street is quiet.
        await run(2);
        expect(horse.isGone, isTrue);

        horse.comeBack();
        expect(horse.isVisible, isTrue);
        await run(6);
        expect(horse.position, home);
        expect(horse.isTied, isTrue);
      });
    }

    test('comes back by itself once nobody has shot for a while', () async {
      final horse = Horse(Vector2(-100, 20), runsLeft: true);
      await street.add(horse);
      await game.ready();
      final home = horse.position.clone();

      horse.bolt();
      await run(6);
      expect(horse.isGone, isTrue);
      // A bang out of sight, before it would come back, keeps it away a
      // while longer.
      await run(Horse.quietTime - 3);
      horse.startle(Vector2.zero());
      await run(2);
      expect(horse.isGone, isTrue);

      await run(Horse.quietTime + 8);
      expect(horse.position, home);
      expect(horse.isTied, isTrue);
    });

    test('called back while still running, comes back once out of sight',
        () async {
      final horse = Horse(Vector2(-100, 20), runsLeft: true);
      await street.add(horse);
      await game.ready();
      final home = horse.position.clone();

      horse.bolt();
      await run(1);
      horse.comeBack();
      await run(12);
      expect(horse.position, home);
      expect(horse.isTied, isTrue);
    });

    test('bolting, takes no notice of another fright', () async {
      final horse = Horse(Vector2(-100, 20), runsLeft: true);
      await street.add(horse);
      await game.ready();

      horse.bolt();
      await run(1);
      final x = horse.position.x;
      horse.bolt();
      await run(.1);
      expect(horse.position.x, lessThan(x));
    });
  });
}
