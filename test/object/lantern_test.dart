// The game is set going here the way a game widget would set it going.
// ignore_for_file: invalid_use_of_internal_member

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/lantern.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameApp game;
  late PositionComponent street;

  setUp(() async {
    game = GameApp(isTouchDevice: false);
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

  for (final kind in [CommonObjectAsset.lamp, CommonObjectAsset.lantern]) {
    test('a bullet through its glass puts out a $kind, and flies on', () async {
      final lamp = Lantern(Vector2(400, 100), kind);
      await street.add(lamp);
      await game.ready();
      expect(lamp.isLit, isTrue);
      expect(lamp.glowCentre, isNotNull);

      final glass = lamp.glass;
      final shooter = PositionComponent();
      final bullet = Bullet(1, shooter: shooter, groundY: 200, distance: 500)
        ..position = Vector2(300, glass.center.dy - Bullet.thickness / 2);
      await street.add(bullet);
      await game.ready();
      await run(.2);

      expect(lamp.isLit, isFalse);
      expect(lamp.glowCentre, isNull);
      expect(bullet.position.x, greaterThan(glass.right));
    });

    test('a bullet past its glass leaves a $kind lit', () async {
      final lamp = Lantern(Vector2(400, 100), kind);
      await street.add(lamp);
      await game.ready();

      final bullet =
          Bullet(1, shooter: PositionComponent(), groundY: 200, distance: 500)
            ..position = Vector2(300, lamp.glass.bottom + 6);
      await street.add(bullet);
      await game.ready();
      await run(.2);

      expect(lamp.isLit, isTrue);
    });
  }
}
