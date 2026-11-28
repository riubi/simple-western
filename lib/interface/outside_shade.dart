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

  /// One paint per band, remade only when the screen's edges move, as on a
  /// resize or while the match shakes.
  final List<Paint> _paints = [Paint(), Paint(), Paint()];
  Rect? _shadedScreen;

  OutsideShade(this.arenaSize, {super.priority});

  @override
  void render(Canvas canvas) {
    final arena = parent;
    if (arena is! PositionComponent) {
      return;
    }

    final screenTopLeft = arena.absoluteToLocal(Vector2.zero());
    final screenBottomRight = arena.absoluteToLocal(game.size);
    final screen =
        Rect.fromPoints(screenTopLeft.toOffset(), screenBottomRight.toOffset());
    final left = screen.left - _margin;
    final right = screen.right + _margin;
    final bottom = screen.bottom + _margin;

    final remake = screen != _shadedScreen;
    _shadedScreen = screen;

    // Where the bands overlap, in the corners, their shades add up smoothly.
    _drawBand(canvas, 0, remake, Rect.fromLTRB(left, 0, 0, bottom), Offset.zero,
        Offset(min(screen.left, -1), 0));
    _drawBand(canvas, 1, remake, Rect.fromLTRB(arenaSize.x, 0, right, bottom),
        Offset(arenaSize.x, 0), Offset(max(screen.right, arenaSize.x + 1), 0));
    _drawBand(
        canvas,
        2,
        remake,
        Rect.fromLTRB(left, arenaSize.y, right, bottom),
        Offset(0, arenaSize.y),
        Offset(0, max(screen.bottom, arenaSize.y + 1)));
  }

  /// Fills [rect] with band [index]'s shade growing from [from] to [to].
  void _drawBand(Canvas canvas, int index, bool remake, Rect rect, Offset from,
      Offset to) {
    if (rect.isEmpty) {
      return;
    }

    final paint = _paints[index];
    if (remake || paint.shader == null) {
      paint.shader = Gradient.linear(from, to, _colors, _stops);
    }
    canvas.drawRect(rect, paint);
  }
}
