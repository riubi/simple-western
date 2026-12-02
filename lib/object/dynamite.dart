import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/effect/blast.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/scene/darkness.dart';

/// A lit stick of dynamite. Thrown, it tumbles end over end through the
/// air, over whatever stands in the way, lands, skips a little further and
/// lies spitting sparks until its fuse burns down, then goes up in a
/// [Blast].
///
/// Its position is the spot on the ground under it, where its shadow is.
class Dynamite extends PositionComponent with HasGameReference<GameApp>, Glow {
  static const _asset = 'objects/dynamite.png';

  /// A frame of the sheet and how big it is drawn: the art's pixels are 4
  /// PNG pixels, drawn at half size, like the props'.
  static final frameSize = Vector2(32, 32);
  static final _drawnSize = frameSize / 2;
  static const frames = 8;

  /// How long the fuse burns, from the throw to the blast.
  static const fuseTime = 2.2;

  /// How long it flies, how high it goes over the straight line from the
  /// hand to the ground, and how long each eighth of a turn takes.
  static const flightTime = .6;
  static const _arcHeight = 34.0;
  static const _turnTime = .045;

  /// Once down, how far it skips on, how high and for how long.
  static const skip = 8.0;
  static const _skipHeight = 3.0;
  static const _skipTime = .16;

  /// How far up from the ground the middle of the stick is drawn, lying.
  static const _lyingRise = 2.0;

  /// How often the fuse spits sparks, how much more often near the end, and
  /// how long before the bang that is: when a bot notices the stick.
  static const _sparkEvery = .07;
  static const _hurriedSparks = .5;
  static const hurryTime = .5;

  /// How far the burning fuse lights up the night.
  static const _glowReach = 34.0;

  static const _shadowWidth = 8.0;
  static const _shadowOpacity = .25;
  static const _shadowFadeHeight = 60.0;

  final Vector2 _from;
  final double _fromHeight;
  final Vector2 _to;

  /// 1 when thrown to the right, -1 to the left.
  final double _direction;

  /// Where it lies once it has come down and skipped on, which its blast
  /// goes up around.
  final Vector2 restingSpot;

  double _age = 0;
  double _height;
  double _sinceSpark = 0;
  final Paint _shadowPaint = Paint()..isAntiAlias = false;

  late final List<Sprite> _sprites;
  late final SpriteComponent _stick;

  /// A stick thrown from a hand [height] over the spot [from] on the
  /// ground, to come down at [to].
  Dynamite({required Vector2 from, required double height, required Vector2 to})
      : this._thrown(from.clone(), height, to.clone(), to.x < from.x ? -1 : 1);

  Dynamite._thrown(this._from, this._fromHeight, this._to, this._direction)
      : _height = _fromHeight,
        restingSpot = _to + Vector2(_direction * skip, 0),
        super(position: _from.clone(), priority: Prioritized.overArena);

  /// How long until it goes off.
  double get fuseLeft => fuseTime - _age;

  bool get _isFlying => _age < flightTime + _skipTime;

  @override
  Future<void> onLoad() async {
    final sheet =
        SpriteSheet(image: await Flame.images.load(_asset), srcSize: frameSize);
    _sprites = [for (var i = 0; i < frames; i++) sheet.getSprite(0, i)];
    await Flame.images.load(Blast.scorchAsset);
    _stick = SpriteComponent(
      sprite: _sprites.first,
      size: _drawnSize,
      anchor: Anchor.center,
      scale: Vector2(_direction, 1),
    );
    _place();
    await add(_stick);
    await super.onLoad();
  }

  @override
  void update(double dt) {
    final wasFlying = _isFlying;
    _age += dt;
    _place();
    if (wasFlying && !_isFlying) {
      // Down for good: in front of what stands further up the ground.
      priority = Prioritized.atGround(position.y) + 1;
      parent?.add(PixelEffects.dust(position.clone(),
          priority: priority + 1, count: 3, spread: 3));
    }

    _sinceSpark += dt;
    final every =
        fuseLeft < hurryTime ? _sparkEvery * _hurriedSparks : _sparkEvery;
    if (_sinceSpark >= every) {
      _sinceSpark = 0;
      parent?.add(PixelEffects.fuseSparks(_fuseTip, priority: priority + 1));
    }

    if (_age >= fuseTime) {
      _blowUp();
      return;
    }
    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final fade = 1 - (_height / _shadowFadeHeight).clamp(0.0, 1.0);
    _shadowPaint.color = Color.fromRGBO(0, 0, 0, _shadowOpacity * fade);
    final width = _shadowWidth * (.5 + fade / 2);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: width, height: 2),
        _shadowPaint);
  }

  /// Puts the stick where it is [_age] seconds after the throw, turned as
  /// far over.
  void _place() {
    if (_age < flightTime) {
      final done = _age / flightTime;
      position
        ..setFrom(_from)
        ..lerp(_to, done);
      _height = _fromHeight * (1 - done) + _arcHeight * 4 * done * (1 - done);
    } else if (_age < flightTime + _skipTime) {
      final done = (_age - flightTime) / _skipTime;
      position.setValues(_to.x + _direction * skip * done, _to.y);
      _height = _skipHeight * 4 * done * (1 - done);
    } else {
      position.setFrom(restingSpot);
      _height = 0;
    }

    _stick
      ..sprite = _sprites[_isFlying ? (_age / _turnTime).floor() % frames : 0]
      ..position.setValues(0, -(_height + _lyingRise).roundToDouble());
  }

  @override
  Offset? get glowCentre => _fuseTip.toOffset();

  @override
  double get glowRadius => _glowReach;

  @override
  double get glowStrength => _sinceSpark < .03 ? 1 : .8;

  /// Where the fuse burns: about the stick's end, whichever way it turns.
  Vector2 get _fuseTip =>
      position +
      Vector2(_direction * 3 * cos(_age / _turnTime * pi / 4),
          -_height - _lyingRise - 2);

  void _blowUp() {
    final arena = parent;
    removeFromParent();
    if (arena == null) {
      return;
    }
    Blast.setOff(
      arena,
      centre: Offset(position.x, position.y - _lyingRise),
      ground: position.y,
      game: game,
    );
  }
}
