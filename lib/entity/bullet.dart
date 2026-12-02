import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/between.dart';
import 'package:simple_western/behavioral/damageable.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/ironclad.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/behavioral/pierceable.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/breakable_object.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/scene/darkness.dart';

/// A bullet, or a shotgun's pellet, in flight: a dark slug with a white-hot
/// tip in a flickering glow, a pale tracer behind it that thins into smoke,
/// and its shadow on the ground. At the end of its range it fades out and
/// drops into the sand. Striking stone or iron, it may glance off and fly
/// on, a ricochet.
class Bullet extends PositionComponent with HasGameReference<GameApp>, Glow {
  static const _strength = 1;
  static const _speed = 800.0;
  static const _trailLength = 28.0;
  static const _length = 5.0;
  static const thickness = 3.0;
  static final _defaultSize = Vector2(_length, thickness);

  static const _slug = Color(0xFF2E1B0C);
  static const _tip = Color(0xFFFFF6C8);
  static const _brightGlow = Color.fromRGBO(255, 200, 90, .35);
  static const _dimGlow = Color.fromRGBO(255, 200, 90, .18);
  static const _flickerTime = .04;

  /// The tracer in thirds, nearest the slug first. Pale, so it shows on
  /// the sand.
  static const _trail = [
    Color.fromRGBO(255, 244, 214, .9),
    Color.fromRGBO(255, 226, 166, .55),
    Color.fromRGBO(168, 156, 136, .3),
  ];
  static const _shadow = Color.fromRGBO(0, 0, 0, .2);

  /// Where the slug, its glow, its hot tip, bright and dim, and its shadow
  /// are drawn when flying right; the shadow from the ground.
  static const _slugRect = Rect.fromLTWH(0, 0, _length, thickness);
  static const _glowRect = Rect.fromLTRB(-1, -1, _length + 1, thickness + 1);
  static const _brightTipRect = Rect.fromLTWH(_length - 2, 1, 2, 1);
  static const _dimTipRect = Rect.fromLTWH(_length - 1, 1, 1, 1);
  static const _shadowRect = Rect.fromLTWH(1, 0, _length - 1, 1);

  /// The last stretch of the range, over which the bullet fades out.
  static const _fadeDistance = 50.0;

  /// How far a bullet's glow reaches at night.
  static const _glowReach = 12.0;

  /// The share of the bullets striking stone or iron that glance off it;
  /// how steeply a ricochet flies off, at least and at most, as how far it
  /// strays up or down for every unit it flies across; and how far it flies
  /// on at most, and the least worth flying.
  static const _ricochetChance = .5;
  static const _ricochetDrift = (least: .2, most: .55);
  static const _ricochetReach = 180.0;
  static const _ricochetLeast = 40.0;

  static final Paint _paint = Paint()..isAntiAlias = false;

  /// 1 flies right, -1 flies left.
  final double _direction;

  /// How far the bullet strays up or down for every unit it flies across,
  /// as a pellet of a shotgun's fan does.
  final double _drift;

  /// What fired the bullet, which it flies out of without hitting: the
  /// shooter, or for a ricochet what it glanced off.
  final PositionComponent _shooter;

  /// Rolls whether the bullet glances off stone or iron, and how. Seeded by
  /// the shot, it rolls the same on every screen.
  final Random _luck;

  /// Whether the bullet glanced off something already: it doesn't again.
  final bool _isRicochet;

  /// The y of the ground under the bullet: the shooter's feet at first.
  double _groundY;
  double _distanceLeft;
  double _travelled = 0;
  double _age = 0;

  /// A bullet that strays by [drift] as it flies and drops into the sand
  /// once it has flown [distance]. Its [luck] rolls whether it glances off
  /// stone or iron; a [ricochet] glanced off [shooter] already.
  Bullet(this._direction,
      {required PositionComponent shooter,
      required double groundY,
      required double distance,
      double drift = 0,
      int luck = 0,
      bool ricochet = false})
      : _shooter = shooter,
        _groundY = groundY,
        _drift = drift,
        _distanceLeft = distance,
        _luck = Random(luck),
        _isRicochet = ricochet,
        super(size: _defaultSize) {
    if (_direction < 0) {
      anchor = Anchor.topRight;
    }
    priority = _depth;
  }

  /// Drawn over what stands on the ground the bullet flies over and under
  /// what stands nearer, as the players and props are sorted: a stray pellet
  /// passes from behind one to in front of another.
  int get _depth => Prioritized.atGround(_groundY) + 1;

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
      if (first == null || _isNearer(targets[i], targets[first], direction)) {
        first = i;
      }
    }
    return first;
  }

  /// Whether a bullet flying in [direction] meets [rect] before [other].
  static bool _isNearer(Rect rect, Rect other, double direction) =>
      direction > 0 ? rect.left < other.left : rect.right > other.right;

  /// Whether a bullet may glance off [target]: stone or iron.
  static bool glancesOff(PositionComponent target) => switch (target) {
        CommonObject(:final asset) => asset.ricochets,
        Ironclad() => true,
        _ => false,
      };

  /// How a bullet striking stone or iron whose ground is [struck], at the
  /// height [at], with [distanceLeft] still to fly, glances off, as [luck]
  /// rolls: half the time, back the way it came, up or down away from the
  /// middle of what it struck, as off a rounded face, as steeply as [luck]
  /// rolls, and on for half the way it had left, up to a most. Null when it
  /// doesn't glance off, or would fly on too short a way to matter.
  static ({double drift, double distance})? ricochet(Random luck,
      {required Rect struck,
      required double at,
      required double distanceLeft}) {
    if (luck.nextDouble() >= _ricochetChance) {
      return null;
    }
    final steepness = luck.between(_ricochetDrift.least, _ricochetDrift.most);
    final distance = min(distanceLeft / 2, _ricochetReach);
    if (distance < _ricochetLeast) {
      return null;
    }
    return (
      drift: at < struck.center.dy ? -steepness : steepness,
      distance: distance,
    );
  }

  @override
  void update(double dt) {
    final step = _speed * dt;
    // The first stretch also reaches back behind the muzzle, so a target
    // standing right against the shooter is hit too. A ricochet starts at
    // the face it glanced off, and nothing stands behind that.
    final behind = _travelled == 0 && !_isRicochet ? _trailLength : 0;
    final rear = _rearX - _direction * behind;
    final startY = position.y;

    position
      ..x += step * _direction
      ..y += step * _drift;
    // Straying, it flies over other ground.
    _groundY += step * _drift;
    priority = _depth;
    _distanceLeft -= step;
    _travelled += step;
    _age += dt;

    final front = _tipX;
    if (!_hitFirstTarget(Rect.fromLTRB(
      min(rear, front),
      min(startY, position.y),
      max(rear, front),
      max(startY, position.y) + size.y,
    ))) {
      if (_distanceLeft < 0) {
        _dropIntoSand();
      }
    }

    super.update(dt);
  }

  /// How far the bullet is turned from flying straight across, as it
  /// strays up or down: a ricochet's tracer slants the way it flies.
  double get _tilt => _direction * atan(_drift);

  @override
  void render(Canvas canvas) {
    final fade = (_distanceLeft / _fadeDistance).clamp(0.0, 1.0);
    final bright = (_age / _flickerTime).floor().isEven;
    // The tracer grows from the muzzle, so it never covers the shooter.
    final trail = min(_trailLength, _travelled);

    // The shadow goes first, under the tracer, slanting the way it does.
    final shadow = _shadowRect.shift(Offset(0, _groundY - position.y));
    final tilt = _tilt;
    if (tilt != 0) {
      _turn(canvas, _mirrored(shadow).center, tilt);
    }
    _draw(canvas, shadow, _shadow, fade);
    if (tilt != 0) {
      // The slug turns about its own middle, not the shadow's.
      canvas.restore();
      _turn(canvas, _mirrored(_slugRect).center, tilt);
    }
    for (final (i, color) in _trail.indexed) {
      _draw(
        canvas,
        Rect.fromLTRB(
            -trail * (i + 1) / _trail.length, 1, -trail * i / _trail.length, 2),
        color,
        fade,
      );
    }
    _draw(canvas, _glowRect, bright ? _brightGlow : _dimGlow, fade);
    _draw(canvas, _slugRect, _slug, fade);
    _draw(canvas, bright ? _brightTipRect : _dimTipRect, _tip, fade);
    if (tilt != 0) {
      canvas.restore();
    }
  }

  /// Turns what is drawn next by [tilt] about [pivot], until restored.
  static void _turn(Canvas canvas, Offset pivot, double tilt) => canvas
    ..save()
    ..translate(pivot.dx, pivot.dy)
    ..rotate(tilt)
    ..translate(-pivot.dx, -pivot.dy);

  /// Draws [drawn], placed for a bullet flying right and mirrored for one
  /// flying left, in [color] faded by [fade].
  void _draw(Canvas canvas, Rect drawn, Color color, double fade) {
    _paint.color = color.withValues(alpha: color.a * fade);
    canvas.drawRect(_mirrored(drawn), _paint);
  }

  /// Where [drawn], placed for a bullet flying right, is for this one.
  Rect _mirrored(Rect drawn) => _direction > 0
      ? drawn
      : Rect.fromLTRB(
          size.x - drawn.right, drawn.top, size.x - drawn.left, drawn.bottom);

  /// The x of the bullet's back end. A bullet flying left is anchored at its
  /// right end, which is then its back.
  double get _rearX => position.x;

  /// The x of the bullet's front end.
  double get _tipX => _rearX + _direction * size.x;

  @override
  Offset? get glowCentre => Offset(_tipX, position.y + size.y / 2);

  @override
  double get glowRadius => _glowReach;

  @override
  double get glowStrength => (_distanceLeft / _fadeDistance).clamp(0.0, 1.0);

  /// Strikes the first player or cover on [path], and touches whatever it
  /// flies through on the way there, such as glass. Returns whether it
  /// struck something.
  ///
  /// Walks the arena's children once, building a list only of what it
  /// flies through: a bullet checks this every frame, so it can't afford
  /// to build them each time.
  bool _hitFirstTarget(Rect path) {
    PositionComponent? first;
    Rect? firstFootprint;
    List<(Pierceable, Rect)>? touched;
    for (final child in parent?.children ?? const <Component>[]) {
      // Glass stops no bullet, but one through it breaks it.
      if (child is Pierceable) {
        final zone = child.pierceZone;
        if (zone != null && zone.overlaps(path)) {
          (touched ??= []).add((child, zone));
        }
      }
      if (child is! PositionComponent ||
          child is! Obstaclable ||
          child == _shooter ||
          (child is CommonObject && !child.asset.isCover) ||
          // A broken prop is still there until the next update.
          (child is BreakableObject && child.eliminated)) {
        continue;
      }

      final footprint = _footprint(child);
      if (!footprint.overlaps(path)) {
        continue;
      }
      final nearest = firstFootprint;
      if (nearest == null || _isNearer(footprint, nearest, _direction)) {
        first = child;
        firstFootprint = footprint;
      }
    }

    final target = first;
    final footprint = firstFootprint;
    // Only what is in front of what the bullet strikes: glass behind cover
    // is safe.
    for (final (glass, zone) in touched ?? const <(Pierceable, Rect)>[]) {
      if (footprint == null || _isNearer(zone, footprint, _direction)) {
        glass.pierce(_direction);
      }
    }
    if (target == null || footprint == null) {
      return false;
    }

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
      game.audio.play(Sound.hit);
      parent?.add(
          PixelEffects.bloodHit(at, _direction, priority: target.priority + 1));
      // In an online duel a player takes damage only on its owner's
      // screen; the owner's report syncs the hit points here.
      if (!target.isRemote) {
        target.damage(_strength);
      }
    } else {
      if (target is BreakableObject) {
        target.flinch(_direction);
      }
      parent?.add(target is Ironclad
          ? PixelEffects.sparks(at, _direction, priority: target.priority + 1)
          : PixelEffects.impact(at, _direction,
              color: target is CommonObject ? target.asset.chipColor : null,
              priority: target.priority + 1));

      if (target is Damageable) {
        game.audio.play(Sound.hit);
        target.damage(_strength);
      }
      if (target
          case CommonObject(asset: CommonObjectAsset(:final struckSound?))) {
        game.audio.play(struckSound);
      }
      if (!_isRicochet && glancesOff(target)) {
        _glanceOff(target, at);
      }
    }
  }

  /// Flies on from [at] off [struck], back the way the bullet came, if it
  /// glances off it.
  void _glanceOff(PositionComponent struck, Vector2 at) {
    // How far it had left where it struck, not past it at the end of the
    // frame's step, so the range doesn't hang on the frame rate.
    final bounce = ricochet(_luck,
        struck: _footprint(struck),
        at: at.y,
        distanceLeft: _distanceLeft + (_tipX - at.x).abs());
    if (bounce == null) {
      return;
    }

    game.audio.play(Sound.ricochet);
    // Iron has struck its sparks already.
    if (struck is! Ironclad) {
      parent?.add(
          PixelEffects.sparks(at, _direction, priority: struck.priority + 1));
    }
    parent?.add(Bullet(-_direction,
        shooter: struck,
        groundY: _groundY,
        distance: bounce.distance,
        drift: bounce.drift,
        ricochet: true)
      // Its back end on the face it glanced off.
      ..position = Vector2(at.x, position.y));
  }

  /// At the end of its range the bullet drops into the sand under it.
  void _dropIntoSand() {
    parent?.add(PixelEffects.dust(Vector2(_tipX, _groundY),
        priority: priority, count: 3, spread: 2));
    removeFromParent();
  }

  /// The part of [target] that stops bullets: a player's drawn figure, or
  /// else its footprint.
  static Rect _footprint(PositionComponent target) =>
      target is Player ? target.body : target.footprint;
}
