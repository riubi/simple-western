import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

/// Where a [TiledBackground] goes from the horizon, at y = 0.
enum TileSpread {
  /// Stands on the horizon, and its top row goes on up to the top of the
  /// screen, as the sky.
  upwards,

  /// Stands on the horizon, as tall as its image, as the mesas.
  alongHorizon,

  /// Lies under the horizon and repeats down to the bottom of the screen,
  /// as the ground.
  downwards,
}

/// An image that repeats without a seam, drawn over the whole width of the
/// screen, so no edge shows however big the screen is or while the match
/// shakes.
class TiledBackground extends PositionComponent with HasGameReference {
  /// How far past the screen it is drawn, so its edges don't show while the
  /// match shakes.
  static const _margin = 8.0;

  final String _asset;
  final TileSpread _spread;

  /// Not anti-aliased, so the sky and the ground meet on the same pixel at
  /// any scale, with no seam along the horizon.
  final Paint _paint = Paint()..isAntiAlias = false;
  double _imageHeight = 0;

  TiledBackground(this._asset, this._spread, {super.position, super.priority});

  @override
  Future<void> onLoad() async {
    final image = (await Sprite.load(_asset)).image;
    final downwards = _spread == TileSpread.downwards;
    _imageHeight = image.height.toDouble();
    _paint.shader = ImageShader(
      image,
      TileMode.repeated,
      downwards ? TileMode.repeated : TileMode.clamp,
      Matrix4.translationValues(0, downwards ? 0 : -_imageHeight, 0).storage,
      // Keeps the pixels square and sharp.
      filterQuality: FilterQuality.none,
    );

    await super.onLoad();
  }

  @override
  void render(Canvas canvas) {
    final screen = Rect.fromPoints(
      absoluteToLocal(Vector2.zero()).toOffset(),
      absoluteToLocal(game.size).toOffset(),
    ).inflate(_margin);

    canvas.drawRect(
      switch (_spread) {
        TileSpread.upwards =>
          Rect.fromLTRB(screen.left, screen.top, screen.right, 0),
        TileSpread.alongHorizon => Rect.fromLTRB(
            screen.left, max(screen.top, -_imageHeight), screen.right, 0),
        TileSpread.downwards =>
          Rect.fromLTRB(screen.left, 0, screen.right, screen.bottom),
      },
      _paint,
    );
  }
}
