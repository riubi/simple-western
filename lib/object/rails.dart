import 'dart:ui';

import 'package:flame/components.dart';

/// The railroad's rails on the ground, under everything that stands on it,
/// across the whole screen along the bottom of the ground it takes. The
/// image repeats along them.
class Rails extends PositionComponent with HasGameReference {
  /// The rails' image, under assets/images: a stretch that repeats without
  /// a seam, drawn at its own size.
  static const asset = 'backgrounds/rails.png';

  /// How far past the screen the railroad is drawn, so its ends don't show
  /// while the match shakes.
  static const _margin = 8.0;

  /// Under the ground's stones, cracks and soot.
  static const _priority = 0;

  final Rect _band;
  final Paint _paint = Paint()..isAntiAlias = false;
  double _top = 0;

  /// The railroad, across the arena along the bottom of [_band].
  Rails(this._band) : super(priority: _priority);

  @override
  Future<void> onLoad() async {
    final image = (await Sprite.load(asset)).image;
    _top = _band.bottom - image.height;
    _paint.shader = ImageShader(
      image,
      TileMode.repeated,
      TileMode.clamp,
      Matrix4.translationValues(0, _top, 0).storage,
      // Keeps the pixels square and sharp.
      filterQuality: FilterQuality.none,
    );

    await super.onLoad();
  }

  @override
  void render(Canvas canvas) {
    final left = absoluteToLocal(Vector2.zero()).x - _margin;
    final right = absoluteToLocal(game.size).x + _margin;
    canvas.drawRect(Rect.fromLTRB(left, _top, right, _band.bottom), _paint);
  }
}
