import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/interface/gradient_background.dart';
import 'package:simple_western/interface/mirrored_background.dart';
import 'package:simple_western/interface/painted_background.dart';
import 'package:simple_western/object/cloud.dart';

class Sky extends PositionComponent with HasGameReference {
  static const _sunHeightFactor = .95;
  static const _cloudMinSpeed = 8.0;
  static const _cloudMaxSpeed = 30.0;
  static const _bottomLimiter = 150;
  static const _topLimiter = 75;
  static const _starterCloudPositions = [-.9, -.4, 0.6, 0.9];

  /// Extra room around the screen covered by the backgrounds, so the edges
  /// don't show while the match shakes.
  static const _edgeMargin = 8.0;

  static const _sun = 'objects/sun.png';
  static const _sky = 'backgrounds/sky-bg.png';

  static const _cloud1 = 'objects/cloud1.png';
  static const _cloud2 = 'objects/cloud2.png';

  static const _topBgColor = Color(0xFFEDA540);
  static const _bottomBgColor = Color(0xFFFADF9E);

  final PaintedBackground _paintedBgComponent = PaintedBackground(_topBgColor);
  final GradientBackground _gradientBgComponent =
      GradientBackground(_topBgColor, _bottomBgColor);
  final SpriteComponent _sunComponent =
      SpriteComponent(anchor: Anchor.topCenter);

  /// Drawn at its own size, like the land, so its pixels stay square and as
  /// big as the land's.
  late final MirroredBackground _skyComponent;

  final List<Sprite> _cloudSprites = [];

  Sky() : super(anchor: Anchor.bottomCenter);

  @override
  Future<void> onLoad() async {
    _sunComponent.sprite = await Sprite.load(_sun);
    _skyComponent = MirroredBackground(
      await Sprite.load(_sky),
      anchor: Anchor.bottomCenter,
    );
    _sunComponent.position.y = -_skyComponent.height * _sunHeightFactor;

    _cloudSprites.addAll([
      await Sprite.load(_cloud1),
      await Sprite.load(_cloud2),
    ]);

    await addAll([
      _paintedBgComponent,
      _gradientBgComponent,
      _skyComponent,
      _sunComponent,
      ..._createClouds(_skyComponent.width / 2),
    ]);

    resize(game.size);

    await super.onLoad();
  }

  @override
  void onChildrenChanged(Component child, ChildrenChangeType type) {
    if (type == ChildrenChangeType.removed) {
      add(_createCloud());
    }

    super.onChildrenChanged(child, type);
  }

  @override
  void onGameResize(Vector2 size) {
    resize(size);

    super.onGameResize(size);
  }

  /// Sizes the backgrounds to cover the whole screen. The match can be scaled
  /// down and moved on small screens, so screen sizes are converted to local
  /// units first.
  void resize(Vector2 screenSize) {
    final localScale = absoluteScale.x;
    if (localScale <= 0) {
      return;
    }

    final screenWidth = screenSize.x / localScale + _edgeMargin * 2;
    final heightAboveSky = absoluteTopLeftPosition.y / localScale;

    _paintedBgComponent
      ..size.x = screenWidth
      ..size.y = heightAboveSky + _edgeMargin;

    _gradientBgComponent
      ..size.x = screenWidth
      ..size.y = _skyComponent.height;
  }

  /// Half the width of the screen in local units: the sky's middle is in the
  /// middle of the screen.
  double get _visibleHalfWidth {
    final localScale = absoluteScale.x;
    return localScale > 0 ? game.size.x / localScale / 2 : 0;
  }

  Cloud _createCloud({double? x}) {
    final randomFactor = Random().nextInt(10) / 9;

    final speed =
        Random().nextInt(100) / 100 * (_cloudMaxSpeed - _cloudMinSpeed) +
            _cloudMinSpeed;

    final sprite = _cloudSprites[(speed % 2).toInt()];

    // New clouds come in from just past the left edge of the sky or of the
    // screen, whichever is further out.
    final cloudStartPosition = x ??
        -max(_skyComponent.width / 2, _visibleHalfWidth) - sprite.srcSize.x;

    final verticalPosition =
        -((_skyComponent.height - _topLimiter - _bottomLimiter) * randomFactor +
            _bottomLimiter);

    return Cloud(speed, sprite, Vector2(cloudStartPosition, verticalPosition));
  }

  List<Cloud> _createClouds(double bgWidth) => [
        for (final horizontalFactor in _starterCloudPositions)
          _createCloud(x: bgWidth * horizontalFactor),
      ];
}
