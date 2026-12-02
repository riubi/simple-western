import 'dart:math';

import 'package:flame/components.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/tiled_background.dart';
import 'package:simple_western/scene/battle.dart';
import 'package:simple_western/config/setting.dart';
import 'package:simple_western/scene/battle_map.dart';
import 'package:simple_western/scene/sky.dart';
import 'package:simple_western/scene/survival.dart';

/// One round: the sky, the ground and the arena with both teams. It ends
/// when a team has fallen; in [Survival], only when the left team, the
/// players, has.
class Match extends PositionComponent with HasGameReference, HasTimeScale {
  static const _finishDelay = 1.0;

  /// How far, in screen pixels, and for how long, in real seconds, the
  /// screen shakes when someone is hit and when someone falls.
  static const _hitShake = (strength: 2.0, time: .12);
  static const _fallShake = (strength: 3.0, time: .25);

  /// How hard the screen shakes at a blast, nearly the whole arena away.
  static const blastShake = (strength: 5.0, time: .35);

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
  final Survival? _survival;

  /// Given in an online duel, so both ends greet with the same phrase and
  /// build the same arena.
  final Random _random;

  bool _isFinished = false;

  /// Where [_fitTo] put the match; shaking moves it around this point.
  final Vector2 _restPosition = Vector2.zero();
  double _shakeStrength = 0;
  double _shakeTimeLeft = 0;
  double _slowMotionTimeLeft = 0;

  /// [sideReserve] is the width to keep free on both sides of the arena, for
  /// example for on-screen controls. Without a [setting], one is picked at
  /// random; either way, the cover is laid out at random. With [survival],
  /// the right team comes in waves. A [random] is given in an online duel,
  /// so both ends build the same match. At [night] it is dark but for the
  /// lamps.
  Match(
    this._leftTeam,
    this._rightTeam, {
    required void Function() onFinish,
    double sideReserve = 0,
    Setting? setting,
    Survival? survival,
    Random? random,
    bool night = false,
  })  : _onFinish = onFinish,
        _sideReserve = sideReserve,
        _survival = survival,
        _random = random ?? Random(),
        _sky = Sky(night: night)..position = battlePosition,
        _battle = Battle(
            _leftTeam,
            _rightTeam,
            _mapOf(setting, random ?? Random(), night: night),
            battleSize,
            battlePosition,
            random: random),
        super(anchor: Anchor.topCenter) {
    final players = _leftTeam.union(_rightTeam).toList();
    players.forEach(_watch);
    players[_random.nextInt(players.length)].sayHello();
  }

  Battle get battle => _battle;

  /// A map of [setting], or of any, laid out by [random], by day or at
  /// [night].
  static BattleMap _mapOf(Setting? setting, Random random,
          {required bool night}) =>
      BattleMap.generate(random,
          setting: setting ?? Setting.any(random),
          size: battleSize,
          night: night);

  @override
  Future<void> onLoad() async {
    _fitTo(game.size);

    // The ground goes over the bottom of the sun setting behind the horizon.
    // Indoors, the far wall goes up to the top of the screen instead of
    // the sky.
    final setting = _battle.map.setting;
    final street = setting.street;
    final survival = _survival;
    await addAll([
      if (!setting.indoors) _sky,
      if (street != null)
        TiledBackground(street,
            setting.indoors ? TileSpread.upwards : TileSpread.alongHorizon,
            position: battlePosition),
      TiledBackground(_battle.map.setting.ground, TileSpread.downwards,
          position: battlePosition),
      _battle,
      if (survival != null) survival,
    ]);

    await super.onLoad();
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

  /// Brings [player] into the right team in the middle of the match, at
  /// [at] in the arena.
  void bringIn(Player player, Vector2 at) {
    _watch(player);
    _battle.bringIn(player, at);
  }

  /// Plays the next moment slowed down, as the last fall of a match.
  void slowDown() {
    timeScale = _slowMotionScale;
    _slowMotionTimeLeft = _slowMotionTime;
  }

  void _watch(Player player) => player
    ..addDamageListener(_onHit)
    ..addEliminationListener(_onFall);

  void _onHit(int hp) => shake(_hitShake);

  void _onFall() {
    shake(_fallShake);

    bool fallen(Set<Player> team) => team.every((player) => player.eliminated);
    final isOver =
        fallen(_leftTeam) || (_survival == null && fallen(_rightTeam));
    if (_isFinished || !isOver) {
      return;
    }

    _isFinished = true;
    slowDown();
    // A component timer pauses with the engine and is removed together with
    // the match, so the result can't pop up after the match was left.
    add(TimerComponent(
      period: _finishDelay,
      removeOnFinish: true,
      onTick: _onFinish,
    ));
  }

  /// Shakes the screen as hard and as long as [kind] says, unless it
  /// already shakes harder.
  void shake(({double strength, double time}) kind) {
    _shakeStrength = max(_shakeStrength, kind.strength);
    _shakeTimeLeft = max(_shakeTimeLeft, kind.time);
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
