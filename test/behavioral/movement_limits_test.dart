import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simple_western/behavioral/borderable.dart';
import 'package:simple_western/behavioral/obstaclable.dart';

class _Arena extends PositionComponent with Borderable {
  _Arena() : super(size: Vector2(100, 100));
}

class _Obstacle extends PositionComponent with Obstaclable {
  _Obstacle() : super(position: Vector2(50, 50), size: Vector2(10, 10));
}

Rect _mover(double x, double y) => Rect.fromLTWH(x, y, 10, 10);

/// Walks [mover] by [step] [times] times, as frames of a game would.
Rect _walk(Obstaclable obstacle, Rect mover, Offset step, int times) {
  var at = mover;
  for (var i = 0; i < times; i++) {
    at = at.shift(obstacle.limitMovement(at, step));
  }
  return at;
}

void main() {
  group('Borderable', () {
    final arena = _Arena();

    test('lets a mover travel inside the bounds', () {
      expect(arena.limitMovement(_mover(40, 40), const Offset(5, -5)),
          const Offset(5, -5));
    });

    test('stops a mover right at the edges, however big the step', () {
      expect(arena.limitMovement(_mover(3, 40), const Offset(-30, 4)),
          const Offset(-3, 4));
      expect(arena.limitMovement(_mover(40, 85), const Offset(2, 60)),
          const Offset(2, 5));
    });

    test('lets a mover that is outside only come back in', () {
      expect(arena.limitMovement(_mover(40, -20), const Offset(0, -5)),
          Offset.zero);
      expect(arena.limitMovement(_mover(40, -20), const Offset(0, 5)),
          const Offset(0, 5));
    });
  });

  group('Obstaclable', () {
    final obstacle = _Obstacle();

    test('stops a mover at the obstacle', () {
      expect(obstacle.limitMovement(_mover(38, 50), const Offset(5, 0)),
          const Offset(2, 0));
    });

    test('lets the mover step away from the obstacle', () {
      expect(obstacle.limitMovement(_mover(40, 50), const Offset(-2, 0)),
          const Offset(-2, 0));
    });

    test('keeps the free axis when sliding along the obstacle', () {
      expect(obstacle.limitMovement(_mover(40, 50), const Offset(2, 3)),
          const Offset(0, 3));
    });

    test('does not let a long frame jump over the obstacle', () {
      expect(obstacle.limitMovement(_mover(20, 50), const Offset(60, 0)),
          const Offset(20, 0));
    });

    test('does not let uneven frames push a mover through', () {
      // A slow frame, then quick ones: the old check let the mover in once
      // it was deeper than the next step.
      var at = _walk(obstacle, _mover(36, 52), const Offset(6, 0), 1);
      at = _walk(obstacle, at, const Offset(2, 0), 20);
      expect(at.right, 50);
    });

    test('lets a mover that is inside walk out', () {
      expect(obstacle.limitMovement(_mover(48, 50), const Offset(-3, 0)),
          const Offset(-3, 0));
    });

    test('lets a mover pass beside the obstacle', () {
      expect(obstacle.limitMovement(_mover(20, 30), const Offset(60, 0)),
          const Offset(60, 0));
    });
  });
}
