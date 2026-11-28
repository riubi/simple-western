import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/entity/bot.dart';

void main() {
  const barrel = Rect.fromLTWH(100, 100, 18, 24);

  group('steps aside', () {
    test('up past what it pushes against when it is nearer the top', () {
      expect(
        Bot.detourAround(const Rect.fromLTWH(79, 90, 21, 27), barrel,
            pushingAcross: true, random: Random(0)),
        ObjectState.up,
      );
    });

    test('down when it is nearer the bottom', () {
      expect(
        Bot.detourAround(const Rect.fromLTWH(79, 110, 21, 27), barrel,
            pushingAcross: true, random: Random(0)),
        ObjectState.down,
      );
    });

    test('sideways when it pushes up or down', () {
      expect(
        Bot.detourAround(const Rect.fromLTWH(85, 124, 21, 27), barrel,
            pushingAcross: false, random: Random(0)),
        ObjectState.left,
      );
      expect(
        Bot.detourAround(const Rect.fromLTWH(105, 124, 21, 27), barrel,
            pushingAcross: false, random: Random(0)),
        ObjectState.right,
      );
    });

    test('across the push against a wall', () {
      for (var seed = 0; seed < 10; seed++) {
        expect(
          Bot.detourAround(const Rect.fromLTWH(0, 50, 21, 27), null,
              pushingAcross: true, random: Random(seed)),
          anyOf(ObjectState.up, ObjectState.down),
        );
      }
    });
  });

  test('is past an obstacle once clear of it along the push', () {
    expect(
        Bot.isPast(
            const Rect.fromLTWH(110, 60, 21, 27), barrel, ObjectState.right),
        isFalse);
    expect(
        Bot.isPast(
            const Rect.fromLTWH(118, 60, 21, 27), barrel, ObjectState.right),
        isTrue);
    expect(
        Bot.isPast(
            const Rect.fromLTWH(79, 60, 21, 27), barrel, ObjectState.left),
        isTrue);
    expect(
        Bot.isPast(
            const Rect.fromLTWH(100, 80, 21, 27), barrel, ObjectState.up),
        isFalse);
    expect(
        Bot.isPast(
            const Rect.fromLTWH(100, 73, 21, 27), barrel, ObjectState.up),
        isTrue);
  });
}
