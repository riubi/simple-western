import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:simple_western/behavioral/between.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/effect/pixel_effects.dart';

/// A tumbleweed the wind rolls across the arena from left to right,
/// bouncing along in a gust of sand. Nobody bumps into it, and bullets fly through it.
///
/// Its position is the spot on the ground under it, where its shadow is.
class Tumbleweed extends PositionComponent {
  /// Its sheet, under assets/images: a square frame for each quarter turn.
  static const asset = 'objects/tumbleweed.png';
  static const frameSide = 15.0;

  /// How far it rolls for a quarter turn.
  static const _quarterTurn = pi * frameSide / 4;

  /// How high and how far it bounces, at least and at most.
  static const _minHop = 2.0;
  static const _maxHop = 10.0;
  static const _minHopLength = 30.0;
  static const _maxHopLength = 64.0;

  /// How much its speed swells and drops with the gusts, and how often.
  static const _gustSwell = .2;
  static const _gustPeriod = 1.6;

  /// How often it blows sand along with it.
  static const _sandEvery = .3;

  static const _shadowWidth = 12.0;
  static const _shadowOpacity = .2;

  final double _speed;
  final double _until;
  final Random _random;
  final Paint _shadowPaint = Paint()..isAntiAlias = false;

  late final List<Sprite> _frames;
  late final SpriteComponent _ball;

  double _rolled = 0;
  double _age = 0;
  double _hopHeight = _maxHop;
  double _hopLength = _maxHopLength;
  double _hopDone = 0;
  double _sandIn = 0;

  /// A tumbleweed starting at [from] that rolls right at about [speed]
  /// until it passes [until].
  Tumbleweed(Vector2 from,
      {required double speed, required double until, Random? random})
      : _speed = speed,
        _until = until,
        _random = random ?? Random(),
        super(position: from);

  /// The frame it shows having rolled [rolled] units.
  static int frameAfter(double rolled) => (rolled / _quarterTurn).floor() % 4;

  @override
  Future<void> onLoad() async {
    final sheet = SpriteSheet(
        image: await Flame.images.load(asset), srcSize: Vector2.all(frameSide));
    _frames = [
      for (var frame = 0; frame < 4; frame++) sheet.getSprite(0, frame)
    ];
    _ball = SpriteComponent(
      sprite: _frames.first,
      size: Vector2.all(frameSide),
      anchor: Anchor.bottomCenter,
    );
    await add(_ball);
    priority = Prioritized.atGround(position.y);

    await super.onLoad();
  }

  @override
  void update(double dt) {
    _age += dt;
    final step =
        _speed * (1 + _gustSwell * sin(_age * 2 * pi / _gustPeriod)) * dt;
    position.x += step;
    _rolled += step;
    _hopDone += step;

    if (_hopDone >= _hopLength) {
      _bounce();
    }
    final hop = _hopDone / _hopLength;
    final height = _hopHeight * 4 * hop * (1 - hop);

    _ball
      ..sprite = _frames[frameAfter(_rolled)]
      ..position.setValues(0, -height);

    _sandIn -= dt;
    if (_sandIn <= 0) {
      _sandIn = _sandEvery;
      parent?.add(PixelEffects.gust(position.clone(), priority: priority + 1));
    }

    if (position.x > _until) {
      removeFromParent();
    }

    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final height = -_ball.position.y;
    final lift = (height / _maxHop).clamp(0.0, 1.0);
    _shadowPaint.color =
        Color.fromRGBO(0, 0, 0, _shadowOpacity * (1 - lift / 2));
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset.zero, width: _shadowWidth * (1 - lift / 3), height: 3),
      _shadowPaint,
    );
  }

  /// It hits the ground, kicks up dust and bounces on: high or low, as the
  /// ground has it.
  void _bounce() {
    _hopDone -= _hopLength;
    if (_hopHeight > _minHop * 2) {
      parent?.add(PixelEffects.dust(position.clone(),
          priority: priority + 1, count: 3, spread: 4));
    }
    _hopHeight = _random.between(_minHop, _maxHop);
    _hopLength = _minHopLength +
        _random.nextDouble() *
            (_maxHopLength - _minHopLength) *
            (_hopHeight / _maxHop);
  }
}
