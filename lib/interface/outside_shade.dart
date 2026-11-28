import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

/// Darkens the ground outside the arena, so players see where it ends. The
/// shade can't be seen at the walls and grows towards the edges of the
/// screen, wherever they are.
///
/// Added to the arena, it uses the arena's units: the ground starts at y = 0
/// and the walls are at x = 0, x = [arenaSize].x and y = [arenaSize].y.
class OutsideShade extends Component with HasGameReference {
  static const _opacity = .42;

  /// How much the shade covers past the screen, so its edge doesn't show
  /// while the match shakes.
  static const _margin = 8.0;

  /// The shade grows with the square of the distance, so it stays faint near
  /// the walls for longer.
  static const _stops = [0.0, .25, .5, .75, 1.0];
  static final _colors = [
    for (final stop in _stops) Color.fromRGBO(0, 0, 0, _opacity * stop * stop),
  ];

  final Vector2 arenaSize;
  final Paint _paint = Paint();

  OutsideShade(this.arenaSize, {super.priority});

  @override
  void render(Canvas canvas) {
    final arena = parent;
    if (arena is! PositionComponent) {
      return;
    }

    final screenTopLeft = arena.absoluteToLocal(Vector2.zero());
    final screenBottomRight = arena.absoluteToLocal(game.size);
    final left = screenTopLeft.x - _margin;
    final right = screenBottomRight.x + _margin;
    final bottom = screenBottomRight.y + _margin;

    // Where the bands overlap, in the corners, their shades add up smoothly.
    _drawBand(canvas, Rect.fromLTRB(left, 0, 0, bottom), Offset.zero,
        Offset(min(screenTopLeft.x, -1), 0));
    _drawBand(
        canvas,
        Rect.fromLTRB(arenaSize.x, 0, right, bottom),
        Offset(arenaSize.x, 0),
        Offset(max(screenBottomRight.x, arenaSize.x + 1), 0));
    _drawBand(
        canvas,
        Rect.fromLTRB(left, arenaSize.y, right, bottom),
        Offset(0, arenaSize.y),
        Offset(0, max(screenBottomRight.y, arenaSize.y + 1)));
  }

  /// Fills [rect] with the shade growing from [from] to [to].
  void _drawBand(Canvas canvas, Rect rect, Offset from, Offset to) {
    if (rect.isEmpty) {
      return;
    }

    _paint.shader = Gradient.linear(from, to, _colors, _stops);
    canvas.drawRect(rect, _paint);
  }
}
