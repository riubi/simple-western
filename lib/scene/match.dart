import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/scene/battle.dart';
import 'package:simple_western/scene/sky.dart';

/// One round: the sky, the land and the arena with both teams.
class Match extends PositionComponent with HasGameReference {
  static const _landAsset = 'backgrounds/land-bg.png';
  static const _bgColor = Color.fromRGBO(194, 142, 50, 1);
  static const _finishDelay = 1.0;

  /// Room kept visible above the arena (phrases, sky) and below it.
  static const _spaceAbove = 30.0;
  static const _spaceBelow = 16.0;

  static final battleSize = Vector2(800, 320);
  static final battlePosition = Vector2(0, 50);

  final Set<Player> _leftTeam;
  final Set<Player> _rightTeam;
  final void Function() _onFinish;
  final double _sideReserve;

  final SpriteComponent _land;
  final Battle _battle;
  final Sky _sky;

  bool _isFinished = false;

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
        _land =
            SpriteComponent(anchor: Anchor.topCenter, position: battlePosition),
        _battle = Battle(_leftTeam, _rightTeam, battleSize, battlePosition),
        super(anchor: Anchor.topCenter) {
    final players = _leftTeam.union(_rightTeam).toList();
    for (final player in players) {
      player.addEliminationListener(_checkForWinner);
    }
    players[Random().nextInt(players.length)].sayHello();
  }

  @override
  Future<void> onLoad() async {
    _land.sprite = await Sprite.load(_landAsset);
    _land.size = _land.sprite!.originalSize;

    _fitTo(game.size);

    await addAll([_land, _sky, _battle]);

    await super.onLoad();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas..drawColor(_bgColor, BlendMode.src));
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
    position = Vector2(
      screenSize.x / 2,
      min(screenSize.y / 2, screenSize.y - bottom * fit),
    );
  }

  void _checkForWinner() {
    final hasWinner = _leftTeam.every((player) => player.eliminated) ||
        _rightTeam.every((player) => player.eliminated);
    if (_isFinished || !hasWinner) {
      return;
    }

    _isFinished = true;
    // A component timer pauses with the engine and is removed together with
    // the match, so the result can't pop up after the match was left.
    add(TimerComponent(
      period: _finishDelay,
      removeOnFinish: true,
      onTick: _onFinish,
    ));
  }
}
