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

class Bullet extends PositionComponent with HasGameReference<GameApp> {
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

  /// Of [targets], the index of the one a bullet meets first on [path], the
  /// stretch it flew through in one update, flying in [direction]. Null when
  /// it meets none.
  ///
  /// Checking the whole stretch means a bullet can't skip over a target when
  /// a frame takes long, and it stops at the nearest of several targets, so
  /// it can't hit someone through the cover in front of them.
  static int? firstHit(List<Rect> targets, Rect path, double direction) {
    int? first;
    for (var i = 0; i < targets.length; i++) {
      if (!targets[i].overlaps(path)) {
        continue;
      }
      if (first == null ||
          (direction > 0
              ? targets[i].left < targets[first].left
              : targets[i].right > targets[first].right)) {
        first = i;
      }
    }
    return first;
  }

  @override
  void update(double dt) {
    final step = _speed * dt;
    // The first stretch also reaches back behind the muzzle, so a target
    // standing right against the shooter is hit too.
    final behind = _travelled == 0 ? _trailLength : 0;
    final rear = _rearX - _direction * behind;

    position.x += step * _direction;
    _distanceLeft -= step;
    _travelled += step;

    final front = _rearX + _direction * size.x;
    if (!_hitFirstTarget(Rect.fromLTRB(
      min(rear, front),
      position.y,
      max(rear, front),
      position.y + size.y,
    ))) {
      if (_distanceLeft < 0) {
        removeFromParent();
      }
    }

    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    canvas
      ..drawRect(_trailRect(), _trailPaint)
      ..drawRect(_coreRect, _corePaint);
  }

  /// The x of the bullet's back end. A bullet flying left is anchored at its
  /// right end, which is then its back.
  double get _rearX => position.x;

  /// Strikes the first player or cover on [path]. Returns whether there was
  /// one.
  bool _hitFirstTarget(Rect path) {
    final targets = [
      for (final target
          in parent?.children.whereType<Obstaclable>() ?? const <Obstaclable>[])
        if (target != _shooter) target,
    ];
    final index = firstHit(
        [for (final target in targets) _footprint(target)], path, _direction);
    if (index == null) {
      return false;
    }

    final target = targets[index];
    final footprint = _footprint(target);
    _strike(
      target,
      Vector2(
        _direction > 0
            ? max(footprint.left, path.left)
            : min(footprint.right, path.right),
        position.y + size.y / 2,
      ),
    );
    removeFromParent();
    return true;
  }

  void _strike(PositionComponent target, Vector2 at) {
    if (target is Player) {
      if (!target.eliminated) {
        target.flinch(_direction);
      }
      parent?.add(
          PixelEffects.bloodHit(at, _direction, priority: target.priority + 1));
    } else {
      parent?.add(PixelEffects.impact(at, _direction,
          color: target is CommonObject ? target.asset.chipColor : null,
          priority: target.priority + 1));
    }

    if (target is Damageable) {
      game.audio.play(Sound.hit);
      target.damage(_strength);
    }
  }

  /// The part of [target] that stops bullets: a player's drawn figure, or
  /// else the hitbox.
  static Rect _footprint(PositionComponent target) {
    if (target is Player) {
      return target.body;
    }

    final topLeft = target.positionOfAnchor(Anchor.topLeft);
    final hitbox = target.children.whereType<RectangleHitbox>().firstOrNull;
    if (hitbox == null) {
      return Rect.fromLTWH(topLeft.x, topLeft.y, target.width, target.height);
    }
    return Rect.fromLTWH(
      topLeft.x + hitbox.position.x,
      topLeft.y + hitbox.position.y,
      hitbox.width,
      hitbox.height,
    );
  }

  /// The trail grows from the muzzle, so it never covers the shooter.
  Rect _trailRect() {
    final length = min(_trailLength, _travelled);
    return _direction > 0
        ? Rect.fromLTWH(-length, 0, length, size.y)
        : Rect.fromLTWH(size.x, 0, length, size.y);
  }
}
