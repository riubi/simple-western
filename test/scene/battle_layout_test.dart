import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/entity/player.dart';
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
        for (final left in [true, false])
          for (var row = 0; row < rows; row++)
            Battle.startOf(width, left: left, row: row),
      ];

  for (final (index, map) in BattleMap.all.indexed) {
    group('map $index', () {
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

  test('each map keeps cover on both halves that bullets cannot break', () {
    for (final map in BattleMap.all) {
      expect(map.half.where((piece) => !piece.$1.isBreakable), isNotEmpty);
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
