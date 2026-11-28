import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/scene/battle.dart';

void main() {
  const width = 800.0;

  test('every piece of cover has a mirrored twin of the same kind', () {
    for (var seed = 0; seed < 20; seed++) {
      final layout = Battle.coverLayout(width, Random(seed));

      for (final (kind, position) in layout) {
        final mirroredX = width - position.x - kind.hitbox.$1;
        expect(
          layout.where((other) =>
              other.$1 == kind &&
              other.$2.y == position.y &&
              (other.$2.x - mirroredX).abs() < 1e-9),
          isNotEmpty,
          reason: 'seed $seed: $kind at $position',
        );
      }
    }
  });

  test('uses only props that stop bullets', () {
    for (var seed = 0; seed < 20; seed++) {
      for (final (kind, _) in Battle.coverLayout(width, Random(seed))) {
        expect(kind.isCover, isTrue);
      }
    }
  });

  test('keeps the cover inside the arena', () {
    for (var seed = 0; seed < 20; seed++) {
      for (final (kind, position) in Battle.coverLayout(width, Random(seed))) {
        expect(position.x, greaterThanOrEqualTo(0));
        expect(position.x + kind.hitbox.$1, lessThanOrEqualTo(width));
        expect(position.y + kind.hitbox.$2, lessThanOrEqualTo(320));
      }
    }
  });
}
