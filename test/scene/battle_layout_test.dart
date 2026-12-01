import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/setting.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/object/explosive_object.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/scene/battle.dart';
import 'package:simple_western/scene/battle_map.dart';

void main() {
  const width = 800.0;
  const height = 320.0;

  /// Teams have up to two players.
  const rows = 2;

  List<Rect> footprints(BattleMap map) => [
        for (final (kind, position) in map.layout(width))
          Rect.fromLTWH(position.x, position.y, kind.hitbox.$1, kind.hitbox.$2),
      ];

  List<Rect> starts() => [
        for (final team in Team.values)
          for (var row = 0; row < rows; row++)
            Battle.startOf(width, team: team, row: row),
      ];

  final maps = {
    for (final (index, map) in BattleMap.all.indexed) 'map $index': map,
    'town': BattleMap.town,
  };

  for (final MapEntry(key: name, value: map) in maps.entries) {
    group(name, () {
      final layout = map.layout(width);

      test('every piece of cover has a mirrored twin of the same kind', () {
        for (final (kind, position) in layout) {
          final mirroredX = width - position.x - kind.hitbox.$1;
          expect(
            layout.where((other) =>
                other.$1 == kind &&
                other.$2.y == position.y &&
                (other.$2.x - mirroredX).abs() < 1e-9),
            isNotEmpty,
            reason: '$kind at $position',
          );
        }
      });

      test('uses only props that stop bullets', () {
        for (final (kind, _) in layout) {
          expect(kind.isCover, isTrue);
        }
      });

      test('keeps the cover inside the arena and apart', () {
        final pieces = footprints(map);
        for (final piece in pieces) {
          expect(piece.left, greaterThanOrEqualTo(0));
          expect(piece.top, greaterThanOrEqualTo(0));
          expect(piece.right, lessThanOrEqualTo(width));
          expect(piece.bottom, lessThanOrEqualTo(height));
        }
        for (var i = 0; i < pieces.length; i++) {
          for (var j = i + 1; j < pieces.length; j++) {
            expect(pieces[i].overlaps(pieces[j]), isFalse,
                reason: '${pieces[i]} and ${pieces[j]}');
          }
        }
      });

      test('leaves room around where the players start', () {
        for (final start in starts()) {
          final room = start.inflate(Battle.teamMargin);
          for (final piece in footprints(map)) {
            expect(room.overlaps(piece), isFalse, reason: '$piece at $start');
          }
        }
      });

      test('keeps the powder out of reach of where any player starts', () {
        for (final (kind, position)
            in layout.where((piece) => piece.$1.explodes)) {
          final blast = Offset(
              position.x + kind.hitbox.$1 / 2, position.y + kind.hitbox.$2 / 2);
          for (final team in Team.values) {
            for (var row = 0; row < MatchSetup.maxPerTeam; row++) {
              final start = Battle.startOf(width, team: team, row: row);
              expect(ExplosiveObject.blastDamage(start.distanceTo(blast)), 0,
                  reason: '$kind at $position, $team row $row');
            }
          }
        }
      });

      test('lets every player walk to every other start', () {
        final reachable = _walkable(footprints(map), width, height,
            Player.standingSize.x, Player.standingSize.y,
            from: starts().first.topLeft);
        for (final start in starts()) {
          expect(reachable(start.left.toInt(), start.top.toInt()), isTrue,
              reason: '$start');
        }
      });
    });
  }

  test('each map keeps cover that bullets cannot break', () {
    for (final map in BattleMap.all) {
      expect(map.half.where((piece) => !piece.$1.isBreakable), isNotEmpty);
    }
  });

  test('one blast in the town sets off the powder barrel next to it', () {
    final powder = [
      for (final (kind, position) in BattleMap.town.layout(width))
        if (kind.explodes && position.x < width / 2)
          Rect.fromLTWH(position.x, position.y, kind.hitbox.$1, kind.hitbox.$2),
    ];
    expect(powder, hasLength(2));
    expect(
        ExplosiveObject.blastDamage(
            powder.last.distanceTo(powder.first.center)),
        greaterThan(0));
  });

  test('the town keeps stone in the middle and on both halves', () {
    expect(BattleMap.town.middle.where((piece) => !piece.$1.isBreakable),
        isNotEmpty);
    expect(BattleMap.town.half.where((piece) => !piece.$1.isBreakable),
        isNotEmpty);
  });

  test('only the town has a street, and the desert props stay outside it', () {
    expect(BattleMap.town.setting, Setting.town);
    expect(Setting.town.street, isNotNull);
    for (final map in BattleMap.all) {
      expect(map.setting, Setting.desert);
    }
    expect(Setting.desert.outside, isNot(contains(CommonObjectAsset.trough)));
    expect(Setting.desert.outside, isNot(contains(CommonObjectAsset.well)));
    for (final setting in Setting.values) {
      for (final plant in setting.plants) {
        expect(plant.isCover, isFalse, reason: '$setting $plant');
      }
      for (final image in [setting.ground, setting.street]) {
        if (image != null) {
          expect(File('assets/images/$image').existsSync(), isTrue,
              reason: image);
        }
      }
    }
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
  });

  test('each map uses the new props', () {
    final kinds = {
      for (final map in BattleMap.all)
        for (final (kind, _) in map.layout(width)) kind,
    };
    expect(
        kinds,
        containsAll([
          CommonObjectAsset.barrel,
          CommonObjectAsset.powderBarrel,
          CommonObjectAsset.crates,
          CommonObjectAsset.rock,
        ]));
  });
}

/// Floods the arena one unit at a time with a mover [moverWidth] by
/// [moverHeight] starting at [from], and tells where it can get to.
bool Function(int x, int y) _walkable(List<Rect> obstacles, double width,
    double height, double moverWidth, double moverHeight,
    {required Offset from}) {
  final columns = (width - moverWidth).toInt() + 1;
  final rows = (height - moverHeight).toInt() + 1;
  final seen = Uint8List(columns * rows);
  bool free(int x, int y) => !obstacles.any(
      Rect.fromLTWH(x.toDouble(), y.toDouble(), moverWidth, moverHeight)
          .overlaps);

  final queue = Queue<(int, int)>()..add((from.dx.toInt(), from.dy.toInt()));
  seen[from.dy.toInt() * columns + from.dx.toInt()] = 1;
  while (queue.isNotEmpty) {
    final (x, y) = queue.removeFirst();
    for (final (nx, ny) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
      if (nx < 0 || ny < 0 || nx >= columns || ny >= rows) {
        continue;
      }
      final index = ny * columns + nx;
      if (seen[index] == 0 && free(nx, ny)) {
        seen[index] = 1;
        queue.add((nx, ny));
      }
    }
  }
  return (x, y) => seen[y * columns + x] == 1;
}
