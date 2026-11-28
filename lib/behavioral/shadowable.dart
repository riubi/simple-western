import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

/// Casts a soft shadow on the ground behind the component, as Flame's
/// Shadow3DDecorator does, but cheaply.
///
/// The decorator draws every shadow through a blurred layer as big as the
/// screen. With a shadow under each fighter, plant and piece of cover that is
/// a few dozen screen-sized blurs every frame, which made the game stutter.
/// Here the sprite is drawn once more, darkened and laid on the ground, with
/// the blur limited to the sprite.
mixin Shadowable on PositionComponent {
  static const sizeFactor = 0.89;
  static const _angle = 2.2;
  static const _opacity = 0.25;
  static const _blur = 1.0;

  /// How far Flame's decorator moves the shadow along the ground before
  /// tilting it, which sets where the slant leans; kept to look the same.
  static const _xShift = 100.0;

  static final Paint _paint = Paint()
    ..colorFilter = const ColorFilter.mode(
        Color.fromRGBO(0, 0, 0, _opacity), BlendMode.srcIn)
    ..imageFilter = ImageFilter.blur(sigmaX: _blur, sigmaY: _blur);

  /// The sprite casting the shadow, where it is drawn in the component and
  /// how big. Null draws no shadow, as while it is still loading.
  ({Sprite sprite, Vector2 position, Vector2 size})? get shadowCaster;

  Float64List? _tilt;
  double _tiltHeight = -1;

  /// Where the shadow starts: the component's feet.
  double get _baseY => size.y * sizeFactor;

  /// The decorator's tilt onto the ground, after moving to [_baseY].
  Float64List get _groundTilt {
    if (_tilt == null || _tiltHeight != size.y) {
      _tiltHeight = size.y;
      _tilt = (Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateX(_angle)
            ..translateByDouble(-_xShift, -_baseY, 0, 1))
          .storage;
    }
    return _tilt!;
  }

  @override
  void render(Canvas canvas) {
    final caster = shadowCaster;
    if (caster != null) {
      canvas
        ..save()
        ..translate(_xShift, _baseY)
        ..transform(_groundTilt);
      caster.sprite.render(
        canvas,
        position: caster.position,
        size: caster.size,
        overridePaint: _paint,
      );
      canvas.restore();
    }

    super.render(canvas);
  }
}
