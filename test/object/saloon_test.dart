// The game is set going here the way a game widget would set it going.
// ignore_for_file: invalid_use_of_internal_member

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/ironclad.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/setting.dart';
import 'package:simple_western/effect/blast.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/bottle.dart';
import 'package:simple_western/object/breakable_object.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/object/iron_object.dart';
import 'package:simple_western/object/mirror.dart';
import 'package:simple_western/object/saloon_table.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameApp game;
  late PositionComponent saloon;

  setUp(() async {
    game = GameApp(isTouchDevice: false);
    game.onGameResize(Vector2(800, 600));
    await game.load();
    game.mount();
    saloon = PositionComponent(size: Vector2(800, 320));
    await game.world.add(saloon);
    await game.ready();
  });

  Future<void> run(double seconds) async {
    for (var time = 0.0; time < seconds; time += 1 / 60) {
      game.update(1 / 60);
    }
    await game.ready();
  }

  /// Fires a bullet right along the row [y], from [x], just short of the
  /// props the tests put at 300 and beyond.
  Future<Bullet> fire(double y, {double x = 260}) async {
    final bullet =
        Bullet(1, shooter: PositionComponent(), groundY: y + 15, distance: 600)
          ..position = Vector2(x, y - Bullet.thickness / 2);
    await saloon.add(bullet);
    await game.ready();
    return bullet;
  }

  Future<T> place<T extends Component>(T prop) async {
    await saloon.add(prop);
    await game.ready();
    return prop;
  }

  List<Bottle> bottles() => saloon.children.whereType<Bottle>().toList();

  group('a table', () {
    test('stands with bottles on it, set out the same in the same place',
        () async {
      // Some tables stand bare: of a few, most have something on them.
      for (var i = 0; i < 6; i++) {
        await place(SaloonTable(Vector2(100 + i * 100, 100)));
      }
      final placed = bottles();
      expect(placed.length, greaterThan(3));
      for (final bottle in placed) {
        final table = bottle.standsOn;
        final top = table.position.y + table.spriteComponent!.position.y;
        expect(bottle.toRect().bottom, lessThan(table.footprint.bottom));
        expect(bottle.toRect().bottom, greaterThan(top));
        expect(bottle.priority, greaterThan(table.priority));
      }

      final again = PositionComponent(size: Vector2(800, 320));
      await game.world.add(again);
      await again.add(SaloonTable(Vector2(100, 100)));
      await game.ready();
      List<(Glassware, double)> on(Iterable<Bottle> some, double x) => [
            for (final bottle in some)
              if (bottle.standsOn.position.x == x)
                (bottle.kind, bottle.position.x),
          ];
      expect(on(again.children.whereType<Bottle>(), 100), on(placed, 100));
    });

    test('lets bullets over it but they break the bottles on it', () async {
      SaloonTable? table;
      for (var x = 300.0; table == null || table.bottles.isEmpty; x += 40) {
        table = await place(SaloonTable(Vector2(x, 100)));
      }
      final bottle = table.bottles.first;
      final bullet = await fire(bottle.toRect().center.dy);
      await run(.5);

      expect(bottle.isBroken, isTrue);
      expect(bottle.isRemoved, isTrue);
      expect(bullet.position.x, greaterThan(table.footprint.right));

      final over = await fire(table.footprint.center.dy);
      await run(.5);
      expect(over.position.x, greaterThan(table.footprint.right));
    });
  });

  group('a mirror', () {
    test('breaks at the first bullet through its glass, which flies on',
        () async {
      final mirror = await place(Mirror(Vector2(400, 60)));
      final glass = mirror.glass;
      final bullet = await fire(glass.center.dy);
      await run(.3);

      expect(mirror.isWhole, isFalse);
      expect(mirror.pierceZone, isNull);
      expect(bullet.position.x, greaterThan(glass.right));
    });

    test('stays whole behind cover that stops the bullet', () async {
      final mirror = await place(Mirror(Vector2(400, 60)));
      final glass = mirror.glass;
      final cover = await place(BreakableObject(
          Vector2(300, glass.center.dy - 12), CommonObjectAsset.upturnedTable));
      expect(cover.footprint.top, lessThan(glass.center.dy));
      expect(cover.footprint.bottom, greaterThan(glass.center.dy));

      await fire(glass.center.dy);
      await run(.3);
      expect(mirror.isWhole, isTrue);
      expect(cover.hp, cover.maxHp - 1);
    });
  });

  test('a blast shatters the glass near it, not further off', () async {
    await Flame.images.load(Blast.scorchAsset);
    final mirror = await place(Mirror(Vector2(400, 60)));
    final far = await place(Mirror(Vector2(700, 60)));

    final glass = mirror.glass;
    Blast.setOff(saloon,
        centre: Offset(glass.right + 20, glass.center.dy),
        ground: glass.bottom,
        game: game);
    await run(.1);

    expect(mirror.isWhole, isFalse);
    expect(far.isWhole, isTrue);
  });

  test('bullets strike sparks off the stove and glance off it, never break it',
      () async {
    final stove =
        await place(IronObject(Vector2(400, 100), CommonObjectAsset.stove));
    expect(stove, isA<Ironclad>());
    expect(Bullet.glancesOff(stove), isTrue);
    expect(CommonObjectAsset.stove.isBreakable, isFalse);
  });

  test('a piano stops bullets with a jangle, and they never break it',
      () async {
    final piano =
        await place(CommonObject(Vector2(400, 100), CommonObjectAsset.piano));
    final bullet = await fire(piano.footprint.center.dy);
    await run(.3);

    expect(bullet.isRemoved, isTrue);
    expect(piano.isRemoved, isFalse);
    expect(CommonObjectAsset.piano.isBreakable, isFalse);
    expect(CommonObjectAsset.piano.struckSound, Sound.piano);
    // The saloon's lasting cover isn't all stoves.
    expect([
      for (final kind in Setting.saloon.cover)
        if (!kind.isBreakable) kind
    ], containsAll([CommonObjectAsset.piano, CommonObjectAsset.stove]));
  });

  test('the saloon is indoors, the only setting that is', () {
    expect([
      for (final setting in Setting.values)
        if (setting.indoors) setting
    ], [
      Setting.saloon
    ]);
    for (final kind in [
      CommonObjectAsset.mirror,
      CommonObjectAsset.cabinet,
    ]) {
      expect(Setting.saloon.frame.map((prop) => prop.$1), contains(kind));
    }
  });
}
