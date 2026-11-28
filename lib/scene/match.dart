import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/mirrored_background.dart';
import 'package:simple_western/scene/battle.dart';
import 'package:simple_western/scene/sky.dart';

/// One round: the sky, the land and the arena with both teams.
class Match extends PositionComponent with HasGameReference, HasTimeScale {
  static const _landAsset = 'backgrounds/land-bg.png';
  static const _bgColor = Color.fromRGBO(194, 142, 50, 1);
  static const _finishDelay = 1.0;

  /// How far, in screen pixels, and for how long, in real seconds, the
  /// screen shakes when someone is hit and when someone falls.
  static const _hitShake = (strength: 2.0, time: .12);
  static const _fallShake = (strength: 3.0, time: .25);

  /// The last fall of a match plays slowed down for a moment.
  static const _slowMotionScale = .4;
  static const _slowMotionTime = .8;

  /// Room kept visible above the arena (phrases, sky) and below it.
  static const _spaceAbove = 30.0;
  static const _spaceBelow = 16.0;

  static final battleSize = Vector2(800, 320);
  static final battlePosition = Vector2(0, 50);

  final Set<Player> _leftTeam;
  final Set<Player> _rightTeam;
  final void Function() _onFinish;
  final double _sideReserve;

  final Battle _battle;
  final Sky _sky;
  final Random _random = Random();

  bool _isFinished = false;

  /// Where [_fitTo] put the match; shaking moves it around this point.
  final Vector2 _restPosition = Vector2.zero();
  double _shakeStrength = 0;
  double _shakeTimeLeft = 0;
  double _slowMotionTimeLeft = 0;

  /// [sideReserve] is the width to keep free on both sides of the arena, for
  /// example for on-screen controls.
  Match(
    this._leftTeam,
    this._rightTeam, {
    required void Function() onFinish,
    double sideReserve = 0,
  })  : _onFinish = onFinish,
        _sideReserve = sideReserve,
        _sky = Sky()..position = battlePosition,
        _battle = Battle(_leftTeam, _rightTeam, battleSize, battlePosition),
        super(anchor: Anchor.topCenter) {
    final players = _leftTeam.union(_rightTeam).toList();
    for (final player in players) {
      player
        ..addDamageListener(_onHit)
        ..addEliminationListener(_onFall);
    }
    players[_random.nextInt(players.length)].sayHello();
  }

  @override
  Future<void> onLoad() async {
    final land = MirroredBackground(
      await Sprite.load(_landAsset),
      anchor: Anchor.topCenter,
      position: battlePosition,
    );

    _fitTo(game.size);

    await addAll([land, _sky, _battle]);

    await super.onLoad();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas..drawColor(_bgColor, BlendMode.src));
  }

  /// [dt] is slowed down by [timeScale] like the rest of the match, while
  /// slow motion and shaking last real time.
  @override
  void update(double dt) {
    super.update(dt);

    final realDt = timeScale > 0 ? dt / timeScale : dt;
    _updateSlowMotion(realDt);
    _updateShake(realDt);
  }

  @override
  void onGameResize(Vector2 size) {
    _fitTo(size);
    super.onGameResize(size);
  }

  /// Keeps the arena on screen. Big windows get the original layout with the
  /// arena just below the centre; short windows lift it, and small screens
  /// scale the whole match down.
  void _fitTo(Vector2 screenSize) {
    if (screenSize.x <= 0 || screenSize.y <= 0) {
      return;
    }

    final top = battlePosition.y - _spaceAbove;
    final bottom = battlePosition.y + battleSize.y + _spaceBelow;
    final width = battleSize.x + _sideReserve * 2;
    final fit = min(
      1.0,
      min(screenSize.x / width, screenSize.y / (bottom - top)),
    );

    scale = Vector2.all(fit);
    _restPosition.setValues(
      screenSize.x / 2,
      min(screenSize.y / 2, screenSize.y - bottom * fit),
    );
    position = _restPosition.clone();
  }

  void _onHit(int hp) => _shake(_hitShake.strength, _hitShake.time);

  void _onFall() {
    _shake(_fallShake.strength, _fallShake.time);

    final hasWinner = _leftTeam.every((player) => player.eliminated) ||
        _rightTeam.every((player) => player.eliminated);
    if (_isFinished || !hasWinner) {
      return;
    }

    _isFinished = true;
    timeScale = _slowMotionScale;
    _slowMotionTimeLeft = _slowMotionTime;
    // A component timer pauses with the engine and is removed together with
    // the match, so the result can't pop up after the match was left.
    add(TimerComponent(
      period: _finishDelay,
      removeOnFinish: true,
      onTick: _onFinish,
    ));
  }

  void _shake(double strength, double time) {
    _shakeStrength = max(_shakeStrength, strength);
    _shakeTimeLeft = max(_shakeTimeLeft, time);
  }

  void _updateShake(double realDt) {
    if (_shakeTimeLeft <= 0) {
      return;
    }

    _shakeTimeLeft -= realDt;
    if (_shakeTimeLeft <= 0) {
      _shakeStrength = 0;
      position.setFrom(_restPosition);
      return;
    }

    // Whole pixels, so the pixel art stays sharp while it shakes.
    double jitter() =>
        ((_random.nextDouble() * 2 - 1) * _shakeStrength).roundToDouble();
    position.setValues(_restPosition.x + jitter(), _restPosition.y + jitter());
  }

  void _updateSlowMotion(double realDt) {
    if (_slowMotionTimeLeft <= 0) {
      return;
    }

    _slowMotionTimeLeft -= realDt;
    if (_slowMotionTimeLeft <= 0) {
      timeScale = 1;
    }
  }
}
