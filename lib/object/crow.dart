import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:simple_western/behavioral/between.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/behavioral/skittish.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/object/tumbleweed.dart';

enum _Flight { sitting, leaving, landing }

/// The crow's poses, in the order of its sheet's frames.
enum _Pose {
  sit,
  peck,
  caw,
  crouch,
  hop,
  wingsUp,
  wingsHalfUp,
  glide,
  wingsHalfDown,
  wingsDown,
  flare,
}

/// One thing a sitting crow does: a pose held for a time. With a hop it
/// hops that far ahead meanwhile; with a turn it turns round first, in a
/// little jump.
typedef _Step = ({_Pose pose, double time, double hop, bool turn});

/// A crow on the ground, minding its business: it pecks, caws, hops about
/// and turns round, and ruffles its wings. A fighter walking up, a bullet
/// flying past, a tumbleweed rolling by, a crow next to it taking off or a
/// blast startles it: it crouches, springs up flapping hard, climbs steeply
/// away from the fright and levels out, gliding now and then, out of the
/// arena. Between waves crows glide back in, flare their wings and land.
///
/// Its position is the spot on the ground under it, where its shadow is.
class Crow extends PositionComponent with Skittish {
  static const _asset = 'objects/crow.png';

  /// A frame of the sheet, and how many poses it holds.
  static final frameSize = Vector2(12, 10);
  static final poses = _Pose.values.length;

  /// How near a fighter may come, how near a bullet or a tumbleweed may
  /// pass, and how near a crow taking off has to be, to startle it.
  static const _shyDistance = 40.0;
  static const _bulletFright = 110.0;
  static const _weedFright = 30.0;
  static const _flockReach = 60.0;

  /// How long a startled crow crouches before it springs up.
  static const _minReaction = .06;
  static const _maxReaction = .2;

  /// How long it sits still between one thing and the next.
  static const _minRest = .5;
  static const _maxRest = 2.2;

  /// A hop: how far, how high and how long; and how far it strays from
  /// where it sat down, so it never wanders off into the cover or out of
  /// the arena.
  static const _hopLength = 6.0;
  static const _hopHeight = 4.0;
  static const _hopTime = .16;
  static const _homeRange = 10.0;

  /// Off the ground: slow across and steep at first, then fast and level.
  static const _takeOffSpeed = 35.0;
  static const _topSpeed = 165.0;
  static const _speedUp = 240.0;
  static const _takeOffClimb = 120.0;
  static const _cruiseClimb = 45.0;
  static const _climbEase = 140.0;

  /// How long each step of a wingbeat lasts: hurried at take-off, easy at
  /// full speed.
  static const _hurriedFlap = .03;
  static const _easyFlap = .06;

  /// Up this high, it glides now and then, for a while, between wingbeats.
  static const _glideHeight = 70.0;
  static const _glideChance = .25;
  static const _minGlide = .25;
  static const _maxGlide = .45;

  /// How far it flies before it is gone from sight.
  static const _flightLength = 600.0;

  /// Where a landing crow comes from, how far off and how high up, how
  /// fast it glides in, how often it beats its wings on the way, and how
  /// near the spot it flares them and slows down, to what share.
  static const _approach = 220.0;
  static const _approachHeight = 140.0;
  static const _landingSpeed = 110.0;
  static const _landingFlap = .055;
  static const _minApproachGlide = .5;
  static const _maxApproachGlide = .9;
  static const _flareDistance = 22.0;
  static const _flareSlowest = .35;

  /// A wingbeat, from the wings up round to up again.
  static const _wingbeat = [
    _Pose.wingsUp,
    _Pose.wingsHalfUp,
    _Pose.glide,
    _Pose.wingsHalfDown,
    _Pose.wingsDown,
    _Pose.wingsHalfDown,
    _Pose.glide,
    _Pose.wingsHalfUp,
  ];

  static const _shadowWidth = 9.0;
  static const _shadowOpacity = .22;
  static const _shadowFadeHeight = 100.0;

  final Random _random;
  final Paint _shadowPaint = Paint()..isAntiAlias = false;

  _Flight _flight;
  double _height;
  double _speed = 0;
  double _climb = 0;
  double _flown = 0;

  /// 1 when it faces right, -1 when left.
  double _facing;

  /// Where it sits, or comes down to sit.
  final Vector2 _spot;

  /// What the sitting crow does now, for how much longer, and what next.
  _Step? _step;
  double _stepLeft = 0;
  final List<_Step> _routine = [];
  double _hopFrom = 0;

  /// How far through its wingbeats a flying crow is, in steps, and how much
  /// longer it glides before it beats its wings again.
  double _wingbeatStep = 0;
  double _glideLeft = 0;

  /// Once startled: how much longer it crouches, and what it flees from.
  ({double left, Vector2 from})? _scare;

  late final List<Sprite> _sprites;
  late final SpriteComponent _bird;
  _Pose _pose;

  /// A crow sitting at [at], facing right or, with [facesLeft], left.
  Crow(Vector2 at, {bool facesLeft = false, Random? random})
      : _random = random ?? Random(),
        _flight = _Flight.sitting,
        _height = 0,
        _facing = facesLeft ? -1 : 1,
        _spot = at.clone(),
        _pose = _Pose.sit,
        super(position: at);

  /// A crow gliding in from the side [fromLeft] says to land at [spot].
  Crow.landing(Vector2 spot, {required bool fromLeft, Random? random})
      : _random = random ?? Random(),
        _flight = _Flight.landing,
        _height = _approachHeight,
        _facing = fromLeft ? 1 : -1,
        _spot = spot.clone(),
        _pose = _Pose.glide,
        super(
            position: spot - Vector2((fromLeft ? 1 : -1) * _approach, 0),
            priority: Prioritized.overArena);

  @override
  Future<void> onLoad() async {
    final sheet =
        SpriteSheet(image: await Flame.images.load(_asset), srcSize: frameSize);
    _sprites = [
      for (final pose in _Pose.values) sheet.getSprite(0, pose.index)
    ];
    _bird = SpriteComponent(
      sprite: _sprites[_pose.index],
      size: frameSize,
      anchor: Anchor.bottomCenter,
      scale: Vector2(_facing, 1),
    );
    _placeBird();
    await add(_bird);

    if (_flight == _Flight.sitting) {
      _sortByFeet();
    }
    await super.onLoad();
  }

  /// Startles the crow with a fright at [from], unless it already flies or
  /// is about to: it crouches, and springs up a moment later. Caught in a
  /// hop, it drops back to the ground first.
  @override
  void startle(Vector2 from) {
    if (_flight != _Flight.sitting || _scare != null) {
      return;
    }
    _scare =
        (left: _random.between(_minReaction, _maxReaction), from: from.clone());
    _routine.clear();
    _step = null;
    _height = 0;
  }

  @override
  void update(double dt) {
    switch (_flight) {
      case _Flight.sitting:
        _sit(dt);
      case _Flight.leaving:
        _flyAway(dt);
      case _Flight.landing:
        _land(dt);
    }
    _placeBird();

    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final fade = 1 - (_height / _shadowFadeHeight).clamp(0.0, 1.0);
    if (fade > 0) {
      _shadowPaint.color = Color.fromRGBO(0, 0, 0, _shadowOpacity * fade);
      final width = _shadowWidth * (.5 + fade / 2);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: width, height: 2),
          _shadowPaint);
    }
  }

  void _sit(double dt) {
    final scare = _scare;
    if (scare != null) {
      _show(_Pose.crouch);
      final left = scare.left - dt;
      if (left > 0) {
        _scare = (left: left, from: scare.from);
      } else {
        _takeOff(scare.from);
      }
      return;
    }

    final fright = _fright();
    if (fright != null) {
      startle(fright);
      return;
    }
    _act(dt);
  }

  /// Goes on with what the crow does, and starts on the next thing once it
  /// is done.
  void _act(double dt) {
    final step = _step;
    if (step == null) {
      _begin();
      return;
    }

    _stepLeft -= dt;
    final done = (1 - _stepLeft / step.time).clamp(0.0, 1.0);
    if (_isJump(step)) {
      position.x = _hopFrom + _facing * step.hop * done;
      _height = _hopHeight * 4 * done * (1 - done);
    }
    if (_stepLeft <= 0) {
      _begin();
    }
  }

  void _begin() {
    if (_routine.isEmpty) {
      _routine.addAll(_nextRoutine());
    }
    var step = _routine.removeAt(0);
    // No room to hop on: it turns round instead.
    if (step.hop != 0 && !_hasRoomAhead(step.hop)) {
      step = (pose: _Pose.hop, time: step.time, hop: 0, turn: true);
    }
    if (step.turn) {
      _facing = -_facing;
      _bird.scale.x = _facing;
    }
    _hopFrom = position.x;
    _height = 0;
    _step = step;
    _stepLeft = step.time;
    _show(step.pose);
  }

  /// A rest, then something to do: a few pecks, a caw, a hop or two, a turn
  /// or a ruffle of the wings.
  List<_Step> _nextRoutine() {
    final steps = [_hold(_Pose.sit, _random.between(_minRest, _maxRest))];
    final roll = _random.nextDouble();
    if (roll < .4) {
      for (var i = 0, pecks = 1 + _random.nextInt(3); i < pecks; i++) {
        steps.addAll([_hold(_Pose.peck, .1), _hold(_Pose.sit, .12)]);
      }
    } else if (roll < .55) {
      steps.addAll([
        _hold(_Pose.caw, .14),
        _hold(_Pose.sit, .1),
        _hold(_Pose.caw, .14),
      ]);
    } else if (roll < .8) {
      for (var i = 0, hops = 1 + _random.nextInt(2); i < hops; i++) {
        steps.addAll([
          _hold(_Pose.crouch, .07),
          (pose: _Pose.hop, time: _hopTime, hop: _hopLength, turn: false),
          _hold(_Pose.crouch, .06),
        ]);
      }
    } else if (roll < .9) {
      steps.addAll([
        _hold(_Pose.crouch, .06),
        (pose: _Pose.hop, time: _hopTime * .75, hop: 0, turn: true),
        _hold(_Pose.crouch, .05),
      ]);
    } else {
      for (var i = 0; i < 2; i++) {
        steps.addAll([_hold(_Pose.hop, .05), _hold(_Pose.sit, .05)]);
      }
    }
    return steps;
  }

  /// A [pose] held still for [time].
  static _Step _hold(_Pose pose, double time) =>
      (pose: pose, time: time, hop: 0, turn: false);

  static bool _isJump(_Step step) => step.hop != 0 || step.turn;

  bool _hasRoomAhead(double distance) =>
      (position.x + _facing * distance - _spot.x).abs() <= _homeRange;

  /// Where something that frightens the crow is, if anything does.
  Vector2? _fright() {
    for (final child in parent!.children) {
      switch (child) {
        case Player() when !child.eliminated:
          final body = child.footprint;
          if (body.distanceTo(position.toOffset()) < _shyDistance) {
            return Vector2(body.center.dx, body.center.dy);
          }
        case Bullet() when child.position.distanceTo(position) < _bulletFright:
          return child.position;
        case Tumbleweed()
            when child.position.distanceTo(position) < _weedFright:
          return child.position;
        case Crow()
            when child != this &&
                child._flight == _Flight.leaving &&
                child.position.distanceTo(position) < _flockReach:
          return child.position;
      }
    }
    return null;
  }

  void _takeOff(Vector2 from) {
    _facing = position.x == from.x
        ? (_random.nextBool() ? 1 : -1)
        : (position.x > from.x ? 1 : -1);
    _bird.scale.x = _facing;
    _flight = _Flight.leaving;
    _scare = null;
    _speed = _takeOffSpeed;
    _climb = _takeOffClimb;
    _wingbeatStep = 0;
    _glideLeft = 0;
    priority = Prioritized.overArena;
    parent?.add(PixelEffects.dust(position.clone(),
        priority: Prioritized.atGround(position.y) + 1, count: 4, spread: 4));
  }

  void _flyAway(double dt) {
    _speed = min(_topSpeed, _speed + _speedUp * dt);
    _climb = max(_cruiseClimb, _climb - _climbEase * dt);
    position.x += _facing * _speed * dt;
    _height += _climb * dt;
    _flown += (_speed + _climb) * dt;

    final pace = ((_speed - _takeOffSpeed) / (_topSpeed - _takeOffSpeed))
        .clamp(0.0, 1.0);
    _beatWings(dt,
        stepTime: _hurriedFlap + (_easyFlap - _hurriedFlap) * pace,
        mayGlide: _height > _glideHeight);

    if (_flown > _flightLength) {
      removeFromParent();
    }
  }

  /// Beats the wings a step every [stepTime], and, if it [mayGlide], now
  /// and then holds them out for a while after a wingbeat.
  void _beatWings(double dt,
      {required double stepTime, required bool mayGlide}) {
    if (_glideLeft > 0) {
      _glideLeft -= dt;
      _show(_Pose.glide);
      return;
    }

    final before = _wingbeatStep.floor() ~/ _wingbeat.length;
    _wingbeatStep += dt / stepTime;
    final step = _wingbeatStep.floor();
    if (mayGlide &&
        step ~/ _wingbeat.length > before &&
        _random.nextDouble() < _glideChance) {
      _glideLeft = _random.between(_minGlide, _maxGlide);
      _wingbeatStep = 0;
      _show(_Pose.glide);
      return;
    }
    _show(_wingbeat[step % _wingbeat.length]);
  }

  void _land(double dt) {
    final spot = _spot;
    final left = (spot.x - position.x).abs();
    final flaring = left < _flareDistance;
    final speed = flaring
        ? _landingSpeed *
            (_flareSlowest + (1 - _flareSlowest) * left / _flareDistance)
        : _landingSpeed;
    final step = min(left, speed * dt);
    position.x += _facing * step;
    _height = _approachHeight * pow((left - step) / _approach, 1.4);

    if (flaring) {
      _show(_Pose.flare);
    } else if (_glideLeft > 0) {
      _glideLeft -= dt;
      _show(_Pose.glide);
    } else {
      // A wingbeat now and then on the way in, gliding between them.
      _wingbeatStep += dt / _landingFlap;
      if (_wingbeatStep >= _wingbeat.length) {
        _wingbeatStep = 0;
        _glideLeft = _random.between(_minApproachGlide, _maxApproachGlide);
      }
      _show(_wingbeat[_wingbeatStep.floor() % _wingbeat.length]);
    }

    if (left - step > 0) {
      return;
    }

    position.setFrom(spot);
    _height = 0;
    _flight = _Flight.sitting;
    _step = null;
    _routine.addAll([_hold(_Pose.crouch, .14), _hold(_Pose.sit, .2)]);
    _show(_Pose.crouch);
    _sortByFeet();
    parent?.add(PixelEffects.dust(position.clone(),
        priority: priority + 1, count: 2, spread: 3));
  }

  void _show(_Pose pose) {
    if (_pose == pose) {
      return;
    }
    _pose = pose;
    _bird.sprite = _sprites[pose.index];
  }

  /// Over its shadow, as high as it is; a flying crow rises a little as
  /// its wings beat down.
  void _placeBird() {
    final lift = _flight != _Flight.sitting &&
            (_pose == _Pose.wingsHalfDown || _pose == _Pose.wingsDown)
        ? 1.0
        : 0.0;
    _bird.position.setValues(0, -(_height + lift).roundToDouble());
  }

  void _sortByFeet() => priority = Prioritized.atGround(position.y);
}
