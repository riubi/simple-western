import 'dart:collection';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/setting.dart';
import 'package:simple_western/effect/blast.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/scene/battle.dart';
import 'package:simple_western/scene/battle_map.dart';

void main() {
  const width = 800.0;
  const height = 320.0;
  final size = Vector2(width, height);

  /// How many maps of each setting to check.
  const seeds = 150;

  BattleMap mapOf(Setting setting, int seed) =>
      BattleMap.generate(Random(seed), setting: setting, size: size);

  Rect footprintOf((CommonObjectAsset, Vector2) piece) =>
      piece.$1.footprintAt(piece.$2);

  List<Rect> footprints(BattleMap map) => map.cover.map(footprintOf).toList();

  final starts = Battle.everyStart(width);

  for (final setting in Setting.values) {
    group('$setting', () {
      final maps = [
        for (var seed = 0; seed < seeds; seed++) mapOf(setting, seed)
      ];

      test('lays out the same map from the same seed', () {
        for (var seed = 0; seed < 10; seed++) {
          final again = mapOf(setting, seed);
          expect(again.setting, setting);
          expect([
            for (final (kind, spot) in again.cover) (kind, spot.x, spot.y)
          ], [
            for (final (kind, spot) in maps[seed].cover) (kind, spot.x, spot.y)
          ]);
        }
      });

      test('lays out different maps from different seeds', () {
        final layouts = {
          for (final map in maps.take(20))
            [for (final (kind, spot) in map.cover) '$kind${spot.x},${spot.y}']
                .join(' '),
        };
        expect(layouts.length, 20);
      });

      test("uses only the setting's cover", () {
        final kinds = setting.coverKinds;
        final used = <CommonObjectAsset>{};
        for (final map in maps) {
          for (final (kind, _) in map.cover) {
            expect(kind.isCover, isTrue, reason: '$kind');
            expect(kinds, contains(kind));
            used.add(kind);
          }
        }
        expect(used, kinds, reason: 'every kind turns up in some map');
      });

      test('keeps the cover inside the arena, off the side walls and apart',
          () {
        for (final map in maps) {
          final pieces = footprints(map);
          for (final piece in pieces) {
            expect(piece.left, greaterThanOrEqualTo(setting.wallRoom));
            expect(piece.top, greaterThanOrEqualTo(0));
            expect(piece.right, lessThanOrEqualTo(width - setting.wallRoom));
            expect(piece.bottom, lessThanOrEqualTo(height));
          }
          for (var i = 0; i < pieces.length; i++) {
            for (var j = i + 1; j < pieces.length; j++) {
              // Room for a player to walk between any two.
              expect(
                  pieces[i].inflate(Player.standingSize.y).overlaps(pieces[j]),
                  isFalse,
                  reason: '${pieces[i]} and ${pieces[j]}');
            }
          }
        }
      });

      test('leaves room around where any player starts', () {
        for (final map in maps) {
          for (final start in starts) {
            final room = start.inflate(Battle.teamMargin);
            for (final piece in footprints(map)) {
              expect(room.overlaps(piece), isFalse, reason: '$piece at $start');
            }
          }
        }
      });

      test('keeps the powder out of reach of where any player starts', () {
        for (final map in maps) {
          for (final piece in map.cover.where((piece) => piece.$1.explodes)) {
            final blast = footprintOf(piece).center;
            for (final start in starts) {
              expect(Blast.damageAt(start.distanceTo(blast)), 0,
                  reason: '$piece, $start');
            }
          }
        }
      });

      test('lets every player walk to every other start', () {
        for (final (seed, map) in maps.indexed) {
          final reachable = _walkable(footprints(map), width, height,
              Player.standingSize.x, Player.standingSize.y,
              from: starts.first.topLeft);
          for (final start in starts) {
            expect(reachable(start.left.toInt(), start.top.toInt()), isTrue,
                reason: 'seed $seed, $start');
          }
        }
      });

      test('gives both teams the same cover, and some that lasts', () {
        String role(CommonObjectAsset kind) => kind.explodes
            ? 'powder'
            : kind.isBreakable
                ? 'soft'
                : 'hard';
        for (final (seed, map) in maps.indexed) {
          final left = <String>[];
          final right = <String>[];
          var middle = 0;
          for (final piece in map.cover) {
            final centre = footprintOf(piece).center.dx;
            if (centre == width / 2) {
              middle++;
            } else {
              (centre < width / 2 ? left : right).add(role(piece.$1));
            }
          }
          expect(left..sort(), right..sort(), reason: 'seed $seed');
          expect(left, contains('hard'), reason: 'seed $seed');
          expect(left.length, greaterThanOrEqualTo(3), reason: 'seed $seed');
          expect(middle, greaterThanOrEqualTo(1), reason: 'seed $seed');
        }
      });

      test('never lays out a mirror image', () {
        for (final (seed, map) in maps.indexed) {
          final mirrored = map.cover.every((piece) {
            final (kind, spot) = piece;
            final mirroredX = width - spot.x - kind.hitbox.$1;
            return map.cover.any((other) =>
                other.$1 == kind &&
                other.$2.y == spot.y &&
                other.$2.x == mirroredX);
          });
          expect(mirrored, isFalse, reason: 'seed $seed');
        }
      });
    });
  }

  test('a duel may be fought in any setting', () {
    final random = Random(1);
    final picked = {for (var i = 0; i < 100; i++) Setting.any(random)};
    expect(picked, Setting.values.toSet());
  });

  test('each setting has its ground, cover and props around', () {
    for (final setting in Setting.values) {
      // Both what bullets break and what they don't: the maps take some
      // of each.
      expect(setting.cover.where((kind) => kind.isBreakable), isNotEmpty,
          reason: '$setting');
      expect(setting.cover.where((kind) => !kind.isBreakable), isNotEmpty,
          reason: '$setting');
      for (final kind in setting.cover) {
        expect(kind.isCover, isTrue, reason: '$setting $kind');
        expect(kind.explodes, isFalse, reason: '$setting $kind');
      }
      for (final plant in setting.plants) {
        expect(plant.isCover, isFalse, reason: '$setting $plant');
      }
      expect(setting.outside.isNotEmpty || setting.frame.isNotEmpty, isTrue,
          reason: '$setting');
      for (final image in [setting.ground, setting.street]) {
        if (image != null) {
          expect(File('assets/images/$image').existsSync(), isTrue,
              reason: image);
        }
      }
    }
    expect(Setting.desert.street, isNull);
    expect(Setting.desert.outside, isNot(contains(CommonObjectAsset.trough)));
    expect(Setting.desert.outside, isNot(contains(CommonObjectAsset.well)));
  });

  test('the town keeps the way in from the sides open', () {
    final (top, bottom) = Setting.town.entry;
    expect(bottom - top, greaterThan(Player.standingSize.y * 3));
    for (final (kind, out, y) in Setting.town.frame) {
      final rows = (y, y + kind.hitbox.$2);
      final nearWall = out < 200;
      final inTheWay = rows.$1 < bottom && rows.$2 > top;
      expect(nearWall && inTheWay, isFalse, reason: '$kind at $out, $y');
    }
    // The bandits step in past the walls, clear of the cover.
    expect(Setting.town.wallRoom, greaterThan(Player.standingSize.x * 3));
  });
}

/// Floods the arena one unit at a time with a mover [moverWidth] by
/// [moverHeight] starting at [from], and tells where it can get to.
bool Function(int x, int y) _walkable(List<Rect> obstacles, double width,
    double height, double moverWidth, double moverHeight,
    {required Offset from}) {
  final columns = (width - moverWidth).toInt() + 1;
  final rows = (height - moverHeight).toInt() + 1;

  // Where the mover's top-left corner can't be: wherever it would overlap
  // an obstacle.
  final blocked = Uint8List(columns * rows);
  for (final obstacle in obstacles) {
    final left = max(0, (obstacle.left - moverWidth).floor() + 1);
    final right = min(columns - 1, obstacle.right.ceil() - 1);
    final top = max(0, (obstacle.top - moverHeight).floor() + 1);
    final bottom = min(rows - 1, obstacle.bottom.ceil() - 1);
    for (var y = top; y <= bottom; y++) {
      for (var x = left; x <= right; x++) {
        blocked[y * columns + x] = 1;
      }
    }
  }

  final seen = Uint8List(columns * rows);
  final queue = Queue<(int, int)>()..add((from.dx.toInt(), from.dy.toInt()));
  seen[from.dy.toInt() * columns + from.dx.toInt()] = 1;
  while (queue.isNotEmpty) {
    final (x, y) = queue.removeFirst();
    for (final (nx, ny) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
      if (nx < 0 || ny < 0 || nx >= columns || ny >= rows) {
        continue;
      }
      final index = ny * columns + nx;
      if (seen[index] == 0 && blocked[index] == 0) {
        seen[index] = 1;
        queue.add((nx, ny));
      }
    }
  }
  return (x, y) => seen[y * columns + x] == 1;
}
