import 'dart:math';

import 'package:flame/components.dart';

/// A far-off vulture circling high over the arena, as if it waits for the
/// loser. It mostly glides, and now and then flaps its wings twice.
class Vulture extends SpriteAnimationComponent {
  static const _asset = 'objects/vulture.png';
  static final _frameSize = Vector2(22, 10);
  static const _flapTime = .14;

  /// How much flatter the circle looks than it is, seen from the side.
  static const _tilt = .3;

  final Vector2 _centre;
  final double _radius;
  final double _glideTime;

  /// Radians a second, and where on the circle it is.
  final double _turnSpeed;
  double _angle;

  /// Circles [centre] [radius] wide once every [period] seconds, starting at
  /// [angle], and glides for [glideTime] seconds between flaps.
  Vulture({
    required Vector2 centre,
    required double radius,
    required double period,
    required double angle,
    required double glideTime,
    super.priority,
  })  : _centre = centre,
        _radius = radius,
        _turnSpeed = 2 * pi / period,
        _angle = angle,
        _glideTime = glideTime,
        super(size: _frameSize, anchor: Anchor.center);

  @override
  Future<void> onLoad() async {
    final [glide, up, down] = [
      for (var frame = 0; frame < 3; frame++)
        await Sprite.load(
          _asset,
          srcPosition: Vector2(frame * _frameSize.x, 0),
          srcSize: _frameSize,
        ),
    ];
    animation = SpriteAnimation.variableSpriteList(
      [glide, up, down, up, down],
      stepTimes: [_glideTime, _flapTime, _flapTime, _flapTime, _flapTime],
    );
    _circle();

    await super.onLoad();
  }

  @override
  void update(double dt) {
    _angle += _turnSpeed * dt;
    _circle();

    super.update(dt);
  }

  void _circle() => position.setValues(
        _centre.x + cos(_angle) * _radius,
        _centre.y + sin(_angle) * _radius * _tilt,
      );
}
