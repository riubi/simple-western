// The game is set going here the way a game widget would set it going.
// ignore_for_file: invalid_use_of_internal_member

import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/borderable.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/railway.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/entity/bot.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/object/railroad.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final size = Vector2(800, 320);
  late GameApp game;
  late PositionComponent street;

  setUp(() async {
    game = GameApp(isTouchDevice: false);
    game.onGameResize(Vector2(800, 600));
    await game.load();
    game.mount();
    street = _Street(size);
    await game.world.add(street);
    await game.ready();
  });

  Future<void> run(double seconds) async {
    for (var time = 0.0; time < seconds; time += 1 / 60) {
      game.update(1 / 60);
    }
    await game.ready();
  }

  Future<Player> fighter(Vector2 at) async {
    final player = Player(KeyBindingSet.none(),
        PlayerAnimationSet.of(Fighter.drifter, team: Team.left))
      ..position = at;
    await street.add(player);
    await game.ready();
    return player;
  }

  test('a bullet glancing off a rock flies back the way it came', () async {
    final rock = CommonObject(Vector2(400, 100), CommonObjectAsset.rock);
    await street.add(rock);
    await game.ready();

    final at = rock.footprint.top + 4;
    var luck = 0;
    while (Bullet.ricochet(Random(luck),
            struck: rock.footprint, at: at, distanceLeft: 400) ==
        null) {
      luck++;
    }
    final bullet = Bullet(1,
        shooter: PositionComponent(), groundY: 124, distance: 500, luck: luck)
      ..position = Vector2(300, at - Bullet.thickness / 2);
    await street.add(bullet);
    await game.ready();
    await run(.2);

    expect(bullet.isMounted, isFalse);
    final ricochets = street.children.whereType<Bullet>().toList();
    expect(ricochets, hasLength(1));
    expect(ricochets.single.position.x, lessThan(rock.footprint.left));
  });

  test('a train runs down whoever stays on the rails', () async {
    final rails = Railway.railroad.bandIn(size);
    await street.add(Railroad(band: rails, width: size.x, seed: 3));
    await game.ready();

    final player = await fighter(Vector2(380, rails.bottom - 30));
    await run(30);
    expect(player.eliminated, isTrue);
  });

  test('a bot gets off the rails when a train whistles', () async {
    final rails = Railway.railroad.bandIn(size);
    await street.add(Railroad(band: rails, width: size.x, seed: 3));
    final bot = Bot(PlayerAnimationSet.of(Fighter.bandit, team: Team.right),
        targets: const [])
      ..position = Vector2(380, rails.bottom - 30);
    await street.add(bot);
    await game.ready();

    await run(30);
    expect(bot.eliminated, isFalse);
  });
}

/// An arena's street, with walls, as a battle has: a bot wandering off
/// it would meet a train before the crossing bells warn it.
class _Street extends PositionComponent with Borderable {
  _Street(Vector2 size) : super(size: size);
}
