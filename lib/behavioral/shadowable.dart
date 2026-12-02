import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

/// A sprite that casts a shadow, and the sheet drawn over it frame for
/// frame, if any, such as a fighter's gun: where they are drawn in the
/// component and how big. The two cast one shadow, as they are one figure.
typedef ShadowCaster = ({
  Sprite sprite,
  Image? over,
  Vector2 position,
  Vector2 size,
});

/// Casts a soft shadow on the ground behind the component, as Flame's
/// Shadow3DDecorator does, but cheaply.
///
/// The decorator draws every shadow through a blurred layer as big as the
/// screen, and even a blur limited to the sprite is an offscreen pass per
/// shadow per frame — with a shadow under each fighter, plant and piece of
/// cover that made phones stutter. So the shadow — the sprite darkened and
/// blurred — is baked into an image, and each frame only draws that image,
/// tilted onto the ground.
///
/// In browsers a bake reads the image back from the GPU, which holds up the
/// frame it happens in. So a sprite sheet's shadows are baked all at once,
/// once for the whole game and every component drawing from that sheet, and
/// before they are needed: [prepare] them while loading.
///
/// A sheet drawn over another, such as a gun over the fighter holding it,
/// is baked into the same shadow: drawn on its own, its shadow would darken
/// the fighter's where they overlap.
mixin Shadowable on PositionComponent {
  static const sizeFactor = 0.89;
  static const _angle = 2.2;
  static const _opacity = 0.25;
  static const _blur = 1.0;

  /// Room left around each frame in the baked image, so the blur's soft
  /// edge, three times its sigma, is not cut off and doesn't reach the next
  /// frame's.
  static const _padding = 3;

  /// How far Flame's decorator moves the shadow along the ground before
  /// tilting it, which sets where the slant leans; kept to look the same.
  static const _xShift = 100.0;

  /// Darkens and blurs the figures, drawn whole first, so overlapping
  /// sheets don't darken each other.
  static final Paint _bakePaint = Paint()
    ..colorFilter = const ColorFilter.mode(
        Color.fromRGBO(0, 0, 0, _opacity), BlendMode.srcIn)
    ..imageFilter = ImageFilter.blur(sigmaX: _blur, sigmaY: _blur);
  static final Paint _drawPaint = Paint();

  /// The shadows baked so far: one image per sprite sheet and the sheet
  /// over it, their frame size and the size the frames are drawn at, laid
  /// out as the sheet's frames.
  static final Map<(Image, Image?, double, double, double, double), Image>
      _bakedSheets = {};

  /// Whether shadows are drawn: not while the night draws a figure again
  /// to let it show through the dark.
  static bool castShadows = true;

  /// The sprite casting the shadow. Null draws no shadow, as while it is
  /// still loading.
  ShadowCaster? get shadowCaster;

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
    if (caster != null && castShadows) {
      final sprite = caster.sprite;
      final frame = sprite.srcSize;
      final cell = _cellOf(caster.size);
      final source = Rect.fromLTWH(
        (sprite.srcPosition.x / frame.x).roundToDouble() * cell.width,
        (sprite.srcPosition.y / frame.y).roundToDouble() * cell.height,
        cell.width,
        cell.height,
      );
      final drawn = Rect.fromLTWH(caster.position.x - _padding,
          caster.position.y - _padding, cell.width, cell.height);

      canvas
        ..save()
        ..translate(_xShift, _baseY)
        ..transform(_groundTilt)
        ..drawImageRect(
            _bakedSheet(sprite.image, caster.over, frame, caster.size),
            source,
            drawn,
            _drawPaint)
        ..restore();
    }

    super.render(canvas);
  }

  /// Bakes the shadows of every frame on [sheet], with [over]'s frames
  /// over its own, cut in frames of [frame] size and drawn at [size],
  /// unless they are baked already.
  static void prepare(Image sheet, Vector2 frame, Vector2 size,
          {Image? over}) =>
      _bakedSheet(sheet, over, frame, size);

  static Image _bakedSheet(
          Image sheet, Image? over, Vector2 frame, Vector2 size) =>
      _bakedSheets.putIfAbsent(
        (sheet, over, frame.x, frame.y, size.x, size.y),
        () => _bake(sheet, over, frame, size),
      );

  /// Where one frame's shadow sits in a baked sheet: the frame drawn at
  /// [size], with the padding round it.
  static Size _cellOf(Vector2 size) => Size(
      size.x.ceilToDouble() + _padding * 2,
      size.y.ceilToDouble() + _padding * 2);

  static Image _bake(Image sheet, Image? over, Vector2 frame, Vector2 size) {
    final columns = max(1, (sheet.width / frame.x).floor());
    final rows = max(1, (sheet.height / frame.y).floor());
    final cell = _cellOf(size);

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)..saveLayer(null, _bakePaint);
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final source =
            Rect.fromLTWH(column * frame.x, row * frame.y, frame.x, frame.y);
        final drawn = Rect.fromLTWH(column * cell.width + _padding,
            row * cell.height + _padding, size.x, size.y);
        canvas.drawImageRect(sheet, source, drawn, _drawPaint);
        if (over != null) {
          canvas.drawImageRect(over, source, drawn, _drawPaint);
        }
      }
    }
    canvas.restore();
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
        (columns * cell.width).round(), (rows * cell.height).round());
    picture.dispose();
    return image;
  }
}
