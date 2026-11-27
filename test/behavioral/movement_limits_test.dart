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

PositionComponent _mover(double x, double y) =>
    PositionComponent(position: Vector2(x, y), size: Vector2(10, 10));

void main() {
  group('Borderable', () {
    final arena = _Arena();

    test('lets a mover travel inside the bounds', () {
      expect(arena.limitMovement(_mover(40, 40), const Offset(5, -5)),
          const Offset(5, -5));
    });

    test('stops each axis separately at the edges', () {
      expect(arena.limitMovement(_mover(0, 40), const Offset(-3, 4)),
          const Offset(0, 4));
      expect(arena.limitMovement(_mover(40, 89), const Offset(2, 3)),
          const Offset(2, 0));
    });
  });

  group('Obstaclable', () {
    final obstacle = _Obstacle();

    test('stops a mover pushing into the obstacle', () {
      // The mover's right edge touches the obstacle's left edge by 1px.
      expect(obstacle.limitMovement(_mover(41, 50), const Offset(2, 0)),
          Offset.zero);
    });

    test('lets the mover step away from the obstacle', () {
      expect(obstacle.limitMovement(_mover(41, 50), const Offset(-2, 0)),
          const Offset(-2, 0));
    });

    test('keeps the free axis when sliding along the obstacle', () {
      expect(obstacle.limitMovement(_mover(41, 50), const Offset(2, 3)),
          const Offset(0, 3));
    });
  });
}
