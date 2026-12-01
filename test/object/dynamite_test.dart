// The game is set going here the way a game widget would set it going.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/bot_skill.dart';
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

    test('lies at the feet of the nearest enemy ahead', () {
      final target = Player.throwTarget(feet, 1,
          states: {},
          arena: arena,
          // Further, nearer, behind.
          enemies: [Vector2(620, 210), Vector2(560, 190), Vector2(330, 200)]);
      expect(target + Vector2(Dynamite.skip, 0), Vector2(560, 190));

      final left = Player.throwTarget(feet, -1,
          states: {ObjectState.down},
          arena: arena,
          enemies: [Vector2(250, 240)]);
      expect(left - Vector2(Dynamite.skip, 0), Vector2(250, 240));
    });

    test('leaves out an enemy behind, off its line, too far or too near', () {
      final target = Player.throwTarget(feet, 1,
          states: {},
          arena: arena,
          enemies: [
            Vector2(350, 200),
            Vector2(500, 200 + 61),
            Vector2(400 + Player.aimReach + 1, 200),
            Vector2(440, 200),
          ]);
      expect(target, Vector2(400 + Player.throwReach, 200));
    });

    test('never lies within blast reach of the thrower', () {
      final thrower = Rect.fromLTWH(feet.x - 10.5, feet.y - 27, 21, 27);
      for (var ahead = 1.0; ahead <= Player.aimReach; ahead++) {
        final target = Player.throwTarget(feet, 1,
            states: {}, arena: arena, enemies: [Vector2(400 + ahead, 200)]);
        final lying = (target + Vector2(Dynamite.skip, 0)).toOffset();
        expect(Blast.reaches(thrower, lying), isFalse, reason: 'at $ahead');
      }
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

    test('notices it only once its sparks hurry, and a slow one not at all',
        () {
      const quick = BotSkill.duelist;
      expect(
          Bot.notices(Dynamite.fuseTime - Dynamite.flightTime, quick), isFalse);
      expect(Bot.notices(Dynamite.hurryTime, quick), isFalse);
      expect(
          Bot.notices(Dynamite.hurryTime - quick.reactionTime, quick), isTrue);
      const slow = BotSkill(reactionTime: Dynamite.hurryTime + .1);
      expect(Bot.notices(0, slow), isFalse);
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

    group('a bot', () {
      late Bot bot;
      late Dynamite stick;

      // A bot wandering about, and a stick that comes to lie at 408, 200.
      setUp(() async {
        bot = Bot(PlayerAnimationSet.of(Fighter.bandit, team: Team.right),
            targets: const [], random: Random(7));
        bot.position = Vector2(100, 100);
        stick = Dynamite(
            from: Vector2(250, 200), height: 15, to: Vector2(400, 200));
        await street.addAll([bot, stick]);
        await game.ready();
      });

      /// Runs the game until the bot notices the stick, then puts the bot
      /// with its body's bottom left corner at [at], and returns where the
      /// blast will be.
      Future<Offset> standAtNotice(Vector2 at) async {
        while (!Bot.notices(stick.fuseLeft - 1 / 60, BotSkill.duelist)) {
          game.update(1 / 60);
        }
        bot.position = at - Vector2(0, bot.size.y);
        return stick.restingSpot.toOffset();
      }

      /// Runs the game until the frame before the stick goes off, calling
      /// [onFrame] after each.
      void runToBang([void Function()? onFrame]) {
        while (stick.fuseLeft > 1.5 / 60) {
          game.update(1 / 60);
          onFrame?.call();
        }
      }

      test('right by the stick when it notices is still caught in the blast',
          () async {
        final blast = await standAtNotice(Vector2(408 - 10.5, 200));
        runToBang();
        expect(Blast.reaches(bot.footprint, blast), isTrue);
      });

      test('near the edge of the blast gets out, and keeps out, steadily',
          () async {
        final blast = await standAtNotice(Vector2(408 + 40, 200));
        expect(Bot.isInBlastReach(bot.footprint, stick.restingSpot), isTrue);

        var wasOut = false;
        var cameBack = false;
        var changes = 0;
        var states = {...bot.currentStates};
        runToBang(() {
          final out = !Blast.reaches(bot.footprint, blast);
          cameBack |= wasOut && !out;
          wasOut |= out;
          if (!_sameStates(states, bot.currentStates)) {
            changes++;
            states = {...bot.currentStates};
          }
        });
        expect(wasOut, isTrue);
        expect(cameBack, isFalse);
        expect(bot.currentStates.contains(ObjectState.left), isFalse);
        expect(changes, lessThan(4));
      });

      test('keeps out of the reach of a stick it notices, walking about',
          () async {
        await standAtNotice(Vector2(408 + 70, 200));
        runToBang(() => expect(
            Bot.isInBlastReach(bot.footprint, stick.restingSpot), isFalse));
      });
    });
  });
}

bool _sameStates(Set<ObjectState> a, Set<ObjectState> b) =>
    a.length == b.length && a.containsAll(b);
