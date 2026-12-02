// The game is set going here the way a game widget would set it going.
// ignore_for_file: invalid_use_of_internal_member

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/entity/bot.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/scene/darkness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a light', () {
    const centre = Offset(200, 100);

    double at(double dx, double dy) =>
        Darkness.lightOf(centre.translate(dx, dy), centre: centre, radius: 80);

    test('is brightest at its middle and fades out softly to its reach', () {
      expect(at(0, 0), 1);
      expect(at(30, 0), lessThan(1));
      expect(at(30, 0), greaterThan(at(60, 0)));
      expect(at(79, 0), greaterThan(0));
      expect(at(81, 0), 0);
      // No steps: a little further out is only a little darker.
      for (var dx = 0.0; dx < 80; dx += 1) {
        expect(at(dx, 0) - at(dx + 1, 0), inInclusiveRange(0, .04));
      }
    });

    test('lies flat on the ground, reaching less far up and down', () {
      expect(at(0, 50), lessThan(at(50, 0)));
      expect(at(0, 61), 0);
    });
  });

  group('at night', () {
    late FlameGame game;
    late PositionComponent street;
    late Darkness darkness;

    setUp(() async {
      game = FlameGame();
      game.onGameResize(Vector2(800, 600));
      await game.load();
      game.mount();
      street = PositionComponent(size: Vector2(800, 320));
      await game.world.add(street);
      darkness = Darkness();
      await street.add(darkness);
      await game.ready();
    });

    Future<Player> fighter(Vector2 at) async {
      final player = Player(KeyBindingSet.none(),
          PlayerAnimationSet.of(Fighter.drifter, team: Team.left),
          isRemote: true)
        ..position = at;
      await street.add(player);
      await game.ready();
      return player;
    }

    test('a fighter shows in the light, or just after it fires', () async {
      final player = await fighter(Vector2(500, 150));
      darkness.update(0);
      expect(darkness.reveals(player), isFalse);

      player.sinceShot = 0;
      expect(darkness.reveals(player), isTrue);
      player.sinceShot = Darkness.shotShows + .1;
      expect(darkness.reveals(player), isFalse);

      await street.add(LightFlash(player.body.center, radius: 70, time: 1));
      await game.ready();
      darkness.update(0);
      expect(darkness.reveals(player), isTrue);
    });

    test('the other side shows only in the light, fading in and out of it',
        () async {
      final mine = Player(KeyBindingSet.none(),
          PlayerAnimationSet.of(Fighter.drifter, team: Team.left))
        ..position = Vector2(100, 150);
      await street.add(mine);
      final enemy = Player(KeyBindingSet.none(),
          PlayerAnimationSet.of(Fighter.bandit, team: Team.right),
          isRemote: true)
        ..position = Vector2(500, 150);
      await street.add(enemy);
      await game.ready();

      void pass(double seconds) {
        for (var t = 0.0; t < seconds; t += 1 / 60) {
          darkness.update(1 / 60);
        }
      }

      pass(1);
      expect(darkness.isFriend(mine), isTrue);
      expect(darkness.isFriend(enemy), isFalse);
      expect(mine.nightFade.opacity, 1);
      expect(enemy.nightFade.opacity, 0);

      final flash = LightFlash(enemy.body.center, radius: 70, time: 5);
      await street.add(flash);
      await game.ready();
      pass(.04);
      expect(enemy.nightFade.opacity, inExclusiveRange(0, 1));
      pass(.2);
      expect(enemy.nightFade.opacity, 1);

      flash.removeFromParent();
      await game.ready();
      pass(.1);
      expect(enemy.nightFade.opacity, inExclusiveRange(0, 1));
      pass(.5);
      expect(enemy.nightFade.opacity, 0);
      expect(mine.nightFade.opacity, 1);
    });

    test('a bot holds its fire at someone in the dark, and shoots once lit',
        () async {
      final target = await fighter(Vector2(500, 150));
      final bot = Bot(PlayerAnimationSet.of(Fighter.bandit, team: Team.right),
          targets: [target])
        ..position = Vector2(300, 150);
      await street.add(bot);
      await game.ready();

      darkness.update(0);
      bot.update(1 / 60);
      expect(bot.currentStates, isNot(contains(ObjectState.shoot)));

      await street.add(LightFlash(target.body.center, radius: 70, time: 5));
      await game.ready();
      darkness.update(0);
      // It thinks again a moment later, and sees.
      for (var t = 0.0; t < 2.5; t += 1 / 60) {
        bot.update(1 / 60);
        if (bot.currentStates.contains(ObjectState.shoot)) {
          break;
        }
      }
      expect(bot.currentStates, contains(ObjectState.shoot));
    });
  });
}
