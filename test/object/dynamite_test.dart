// The game is set going here the way a game widget would set it going.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/effect/blast.dart';
import 'package:simple_western/entity/bot.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/object/dynamite.dart';

import '../png.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the stick's sheet turns it over in eight square frames", () {
    expect(pngSize('assets/images/objects/dynamite.png'),
        (Dynamite.frameSize.x * Dynamite.frames, Dynamite.frameSize.y));
  });

  test('the fuse burns until the stick has long been down', () {
    expect(Dynamite.fuseTime, greaterThan(Dynamite.flightTime * 3));
  });

  group('a stick thrown', () {
    final arena = Vector2(800, 320);
    final feet = Vector2(400, 200);

    test('comes down well past a blast from the thrower', () {
      final target = Player.throwTarget(feet, 1, states: {}, arena: arena);
      expect(target, Vector2(400 + Player.throwReach, 200));
      final thrower = Rect.fromLTWH(feet.x - 10, feet.y - 27, 21, 27);
      expect(Bot.isInBlastReach(thrower, target), isFalse);
    });

    test('flies left when the fighter faces left', () {
      expect(Player.throwTarget(feet, -1, states: {}, arena: arena).x,
          400 - Player.throwReach);
    });

    test('goes further up or down the ground while walking up or down', () {
      final up = Player.throwTarget(feet, 1,
          states: {ObjectState.up, ObjectState.shoot}, arena: arena);
      final down =
          Player.throwTarget(feet, 1, states: {ObjectState.down}, arena: arena);
      expect(up.y, lessThan(feet.y));
      expect(down.y, greaterThan(feet.y));
      expect(up.x, down.x);
    });

    test('stays inside the arena, room left to skip on', () {
      final atWall = Player.throwTarget(Vector2(780, 310), 1,
          states: {
            ObjectState.down,
          },
          arena: arena);
      expect(atWall.x + Dynamite.skip, lessThan(arena.x));
      expect(atWall.y, lessThanOrEqualTo(arena.y));
      final atTop = Player.throwTarget(Vector2(20, 30), -1,
          states: {ObjectState.up}, arena: arena);
      expect(atTop.x - Dynamite.skip, greaterThan(0));
      expect(atTop.y, greaterThanOrEqualTo(Player.standingSize.y));
    });
  });

  group('a fighter', () {
    Player fighter() => Player(KeyBindingSet.none(),
        PlayerAnimationSet.of(Fighter.drifter, team: Team.left));

    test('throws the sticks it has, and no more', () {
      final player = fighter();
      expect(player.sticks, Player.startSticks);
      for (var i = 0; i < Player.startSticks + 1; i++) {
        player.throwDynamite(Vector2(10, 10), Vector2(160, 30));
      }
      expect(player.sticks, 0);
    });

    test('a bot carries none, and is given none', () {
      final bot = Bot(PlayerAnimationSet.of(Fighter.bandit, team: Team.right),
          targets: const []);
      bot.giveStick();
      expect(bot.carriesDynamite, isFalse);
      expect(bot.sticks, 0);
    });

    test('is given sticks up to the most it carries', () {
      final player = fighter();
      for (var i = 0; i < 5; i++) {
        player.giveStick();
      }
      expect(player.sticks, Player.mostSticks);
    });

    test('tells where its stick leaves the hand and comes down', () {
      final player = fighter();
      (Vector2, Vector2)? thrown;
      player.onThrow = (hand, target) => thrown = (hand, target);
      player.throwDynamite(Vector2(10, 12), Vector2(160, 40));
      expect(thrown, (Vector2(10, 12), Vector2(160, 40)));
    });
  });

  group('a bot', () {
    const body = Rect.fromLTWH(100, 100, 21, 27);

    test('keeps away from a stick whose blast would reach it', () {
      expect(Bot.isInBlastReach(body, Vector2(130, 127)), isTrue);
      expect(Bot.isInBlastReach(body, Vector2(121 + Blast.radius + 20, 127)),
          isFalse);
    });

    test('runs straight away from it', () {
      expect(Bot.awayFrom(body, Vector2(130, 140)),
          {ObjectState.left, ObjectState.up});
      expect(Bot.awayFrom(body, Vector2(90, 100)),
          {ObjectState.right, ObjectState.down});
    });
  });

  group('in the arena', () {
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

    test('flies over to where it was thrown, skips on and lies there',
        () async {
      final stick =
          Dynamite(from: Vector2(100, 200), height: 15, to: Vector2(250, 220));
      await street.add(stick);
      await game.ready();

      await run(Dynamite.flightTime / 2);
      expect(stick.position.x, closeTo(175, 6));

      await run(Dynamite.flightTime);
      expect(stick.position, stick.restingSpot);
      expect(stick.restingSpot, Vector2(250 + Dynamite.skip, 220));
      expect(stick.isMounted, isTrue);
    });

    test('a bot runs out of reach of the blast before the fuse burns down',
        () async {
      final bot = Bot(PlayerAnimationSet.of(Fighter.bandit, team: Team.right),
          targets: const []);
      bot.position = Vector2(300, 150);
      await street.add(bot);
      await game.ready();

      final feet =
          Vector2(bot.position.x + bot.size.x / 2, bot.position.y + bot.size.y);
      final stick = Dynamite(
          from: feet - Vector2(Player.throwReach, 0),
          height: 15,
          to: feet - Vector2(Dynamite.skip, 0));
      await street.add(stick);
      await game.ready();
      expect(Bot.isInBlastReach(bot.footprint, stick.restingSpot), isTrue);

      // Straight away from it, across and up or down at once, as with no
      // one to fight nothing but running from it does.
      var ranAway = false;
      for (var time = 0.0; time < Dynamite.fuseTime - .1; time += 1 / 60) {
        game.update(1 / 60);
        final states = bot.currentStates;
        ranAway |= states.length == 2 &&
            states.containsAll(Bot.awayFrom(bot.footprint, stick.restingSpot));
      }
      await game.ready();
      expect(ranAway, isTrue);
      expect(Bot.isInBlastReach(bot.footprint, stick.restingSpot), isFalse);
    });
  });
}
