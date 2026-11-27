import 'package:flame/collisions.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/config/game_mode.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/platforms.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/entity/bot.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/touch_controls.dart';
import 'package:simple_western/scene/match.dart';
import 'package:simple_western/screens/menu.dart';

class GameApp extends FlameGame
    with HasKeyboardHandlerComponents, HasCollisionDetection {
  final GameAudio audio = GameAudio();
  final bool isTouchDevice;

  late final Menu _menu;
  Match? _match;
  TouchControls? _touchControls;

  GameApp({bool? isTouchDevice})
      : isTouchDevice = isTouchDevice ?? Platforms.isTouchDevice() {
    collisionDetection = StandardCollisionDetection();
  }

  /// Two people can't share a phone screen, so touch devices get solo modes.
  List<GameMode> get availableModes => [
        for (final mode in GameMode.values)
          if (!isTouchDevice || !mode.needsTwoPlayers) mode,
      ];

  @override
  Future<void> onLoad() async {
    _menu = Menu(
      modes: availableModes,
      audio: audio,
      isTouchDevice: isTouchDevice,
      onStart: startMatch,
      onStop: stopMatch,
    );
    add(_menu);

    await audio.preload();

    await super.onLoad();
  }

  void startMatch(GameMode mode) {
    stopMatch();

    final Set<Player> leftTeam = {Player.createFirst()};
    final Set<Player> rightTeam = {};

    switch (mode) {
      case GameMode.pvp:
        rightTeam.add(Player.createSecond());
      case GameMode.pve:
        rightTeam.add(_createBot(targets: leftTeam));
      case GameMode.battle:
        leftTeam.add(Player(
            KeyBindingSet.arrows(), PlayerAnimationSet.firstSkin(),
            label: '2'));
        rightTeam
          ..add(_createBot(targets: leftTeam))
          ..add(_createBot(targets: leftTeam));
    }

    final match = Match(
      leftTeam,
      rightTeam,
      onFinish: _onMatchFinished,
      sideReserve: isTouchDevice ? TouchControls.sideReserve : 0,
    );
    _match = match;
    add(match);

    if (isTouchDevice) {
      final controls =
          TouchControls(leftTeam.first, onPause: _menu.togglePause);
      _touchControls = controls;
      add(controls);
    }

    audio.playMusic(Music.match);
  }

  void stopMatch() {
    _match?.removeFromParent();
    _touchControls?.removeFromParent();
    _match = null;
    _touchControls = null;
  }

  void _onMatchFinished() {
    audio.playMusic(Music.lobby);
    _menu.openEndGameMenu();
  }

  Bot _createBot({required Set<Player> targets}) =>
      Bot(PlayerAnimationSet.secondSkin(), targets: targets);
}
