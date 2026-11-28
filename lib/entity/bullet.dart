import 'dart:math';
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/damageable.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/common_object.dart';

class Bullet extends PositionComponent
    with CollisionCallbacks, HasGameReference<GameApp> {
  static const _strength = 1;
  static const _speed = 800.0;
  static const _distance = 400.0;
  static const _extraDistance = 250;
  static const _trailLength = 28.0;
  static const _length = 5.0;
  static const thickness = 3.0;
  static final _defaultSize = Vector2(_length, thickness);

  static final Paint _corePaint = Paint()
    ..color = const Color.fromARGB(255, 0, 0, 0);
  static final Paint _trailPaint = Paint()
    ..color = const Color.fromARGB(255, 255, 212, 144);

  /// 1 flies right, -1 flies left.
  final double _direction;
  final PositionComponent _shooter;
  double _distanceLeft;
  double _travelled = 0;

  late final Rect _coreRect = Rect.fromLTWH(0, 0, size.x, size.y);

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

    if (other is Player && !other.eliminated) {
      other.flinch(_direction);
      _addImpact(PixelEffects.bloodHit(_head, _direction,
          priority: other.priority + 1));
    } else if (other is Obstaclable) {
      _addImpact(PixelEffects.impact(_head, _direction,
          color: other is CommonObject ? other.asset.chipColor : null,
          priority: other.priority + 1));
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

  /// The bullet's front end. A bullet flying left is anchored at its right
  /// end, so its front is one length to the left of its position.
  Vector2 get _head =>
      Vector2(position.x + _direction * size.x, position.y + size.y / 2);

  void _addImpact(Component impact) => parent?.add(impact);

  @override
  void update(double dt) {
    position.x += _speed * dt * _direction;
    _distanceLeft -= _speed * dt;
    _travelled += _speed * dt;
    if (_distanceLeft < 0) {
      removeFromParent();
    }

    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    canvas
      ..drawRect(_trailRect(), _trailPaint)
      ..drawRect(_coreRect, _corePaint);
  }

  /// The trail grows from the muzzle, so it never covers the shooter.
  Rect _trailRect() {
    final length = min(_trailLength, _travelled);
    return _direction > 0
        ? Rect.fromLTWH(-length, 0, length, size.y)
        : Rect.fromLTWH(size.x, 0, length, size.y);
  }
}
