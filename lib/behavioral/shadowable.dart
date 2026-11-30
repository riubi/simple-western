import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

/// Casts a soft shadow on the ground behind the component, as Flame's
/// Shadow3DDecorator does, but cheaply.
///
/// The decorator draws every shadow through a blurred layer as big as the
/// screen, and even a blur limited to the sprite is an offscreen pass per
/// shadow per frame — with a shadow under each fighter, plant and piece of
/// cover that made phones stutter. So the shadow — the sprite darkened and
/// blurred — is baked into an image the first time a sprite shows, and each
/// frame only draws that image, tilted onto the ground.
mixin Shadowable on PositionComponent {
  static const sizeFactor = 0.89;
  static const _angle = 2.2;
  static const _opacity = 0.25;
  static const _blur = 1.0;

  /// Room left around the sprite in the baked image, so the blur's soft
  /// edge is not cut off.
  static const _padding = 2.0;

  /// How far Flame's decorator moves the shadow along the ground before
  /// tilting it, which sets where the slant leans; kept to look the same.
  static const _xShift = 100.0;

  static final Paint _bakePaint = Paint()
    ..colorFilter = const ColorFilter.mode(
        Color.fromRGBO(0, 0, 0, _opacity), BlendMode.srcIn)
    ..imageFilter = ImageFilter.blur(sigmaX: _blur, sigmaY: _blur);
  static final Paint _drawPaint = Paint();

  /// The sprite casting the shadow, where it is drawn in the component and
  /// how big. Null draws no shadow, as while it is still loading.
  ({Sprite sprite, Vector2 position, Vector2 size})? get shadowCaster;

  /// The shadows baked so far: one per sprite this component has shown, at
  /// the size it is drawn.
  final Map<(Sprite, int, int), Image> _bakedShadows = {};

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
        ..transform(_groundTilt)
        ..drawImage(
            _bakedShadow(caster),
            caster.position.toOffset() - const Offset(_padding, _padding),
            _drawPaint)
        ..restore();
    }

    super.render(canvas);
  }

  /// The caster's shadow as an image: baked on first use, reused after.
  Image _bakedShadow(
          ({Sprite sprite, Vector2 position, Vector2 size}) caster) =>
      _bakedShadows.putIfAbsent(
        (caster.sprite, caster.size.x.round(), caster.size.y.round()),
        () => _bake(caster),
      );

  static Image _bake(({Sprite sprite, Vector2 position, Vector2 size}) caster) {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.translate(_padding, _padding);
    caster.sprite.render(canvas, size: caster.size, overridePaint: _bakePaint);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      caster.size.x.ceil() + (_padding * 2).round(),
      caster.size.y.ceil() + (_padding * 2).round(),
    );
    picture.dispose();
    return image;
  }

  @override
  void onRemove() {
    for (final image in _bakedShadows.values) {
      image.dispose();
    }
    _bakedShadows.clear();
    super.onRemove();
  }
}
