import 'dart:math';
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/damageable.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/game_app.dart';

class Bullet extends PositionComponent
    with CollisionCallbacks, HasGameReference<GameApp> {
  static const _strength = 1;
  static const _speed = 800.0;
  static const _distance = 400.0;
  static const _extraDistance = 250;
  static const _trailLength = 28.0;
  static final _defaultSize = Vector2(5, 3);

  static final Paint _corePaint = Paint()
    ..color = const Color.fromARGB(255, 0, 0, 0);
  static final Paint _trailPaint = Paint()
    ..color = const Color.fromARGB(255, 255, 212, 144);

  /// 1 flies right, -1 flies left.
  final double _direction;
  final PositionComponent _shooter;
  double _distanceLeft;

  late final Rect _coreRect = Rect.fromLTWH(0, 0, size.x, size.y);
  late final Rect _trailRect = _direction > 0
      ? Rect.fromLTWH(-_trailLength, 0, _trailLength, size.y)
      : Rect.fromLTWH(size.x, 0, _trailLength, size.y);

  Bullet(this._direction, {required PositionComponent shooter})
      : _shooter = shooter,
        _distanceLeft = _distance + Random().nextInt(_extraDistance),
        super(size: _defaultSize) {
    if (_direction < 0) {
      anchor = Anchor.topRight;
    }
  }

  @override
  Future<void> onLoad() async {
    // The hitbox covers the trail too, so on a slow device a fast bullet
    // can't skip over a target between two frames.
    await add(RectangleHitbox(
      position: Vector2(_direction > 0 ? -_trailLength : 0, 0),
      size: Vector2(size.x + _trailLength, size.y),
      isSolid: true,
    ));
    await super.onLoad();
  }

  @override
  void onCollisionStart(
    Set<Vector2> intersectionPoints,
    PositionComponent other,
  ) {
    if (other == _shooter) {
      return;
    }

    if (other is Damageable) {
      game.audio.play(Sound.hit);
      other.damage(_strength);
    }

    if (other is Obstaclable) {
      removeFromParent();
    }

    super.onCollisionStart(intersectionPoints, other);
  }

  @override
  void update(double dt) {
    position.x += _speed * dt * _direction;
    _distanceLeft -= _speed * dt;
    if (_distanceLeft < 0) {
      removeFromParent();
    }

    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    canvas
      ..drawRect(_trailRect, _trailPaint)
      ..drawRect(_coreRect, _corePaint);
  }
}
