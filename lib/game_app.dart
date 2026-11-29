import 'dart:math';

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/config/game_mode.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/platforms.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/entity/bot.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/touch_controls.dart';
import 'package:simple_western/online/net_sync.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/peer_transport.dart';
import 'package:simple_western/scene/battle_map.dart';
import 'package:simple_western/scene/match.dart';
import 'package:simple_western/scene/survival.dart';
import 'package:simple_western/screens/menu.dart';

class GameApp extends FlameGame with HasKeyboardHandlerComponents {
  final GameAudio audio = GameAudio();
  final bool isTouchDevice;

  /// The game widget's keyboard focus, handed to it in main. A text field in
  /// an overlay, as the online lobby's, takes the focus away, and only
  /// asking for it back brings the keyboard controls back.
  final FocusNode focusNode = FocusNode();

  late final Menu _menu;
  Match? _match;
  TouchControls? _touchControls;
  PeerTransport? _peer;

  GameApp({bool? isTouchDevice})
      : isTouchDevice = isTouchDevice ?? Platforms.isTouchDevice();

  /// Whether the game is paused with its menu open, rather than over or in
  /// the lobby.
  bool get isPauseMenuOpen => _menu.isPauseOpen;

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
      onStartOnline: startOnlineMatch,
    );
    add(_menu);

    await audio.preload();

    await super.onLoad();
  }

  void startMatch(GameMode mode) {
    stopMatch();

    final Set<Player> leftTeam = {Player.createFirst()};
    final Set<Player> rightTeam = {};
    // Bots look like none of the people and none of each other.
    final botFighters = [Fighter.sheriff, Fighter.bandit, Fighter.ranger]
      ..shuffle();

    switch (mode) {
      case GameMode.pvp:
        rightTeam.add(Player.createSecond());
      case GameMode.pve:
        rightTeam.add(_createBot(botFighters.removeLast(), targets: leftTeam));
      case GameMode.survivalCoop:
        leftTeam.add(Player.createSecond());
      case GameMode.survival:
        // The bandits come later, in waves.
        break;
    }
    final survival = mode.isSurvival ? Survival(leftTeam) : null;

    final match = Match(
      leftTeam,
      rightTeam,
      onFinish: _onMatchFinished,
      sideReserve: isTouchDevice ? TouchControls.sideReserve : 0,
      map: survival != null ? BattleMap.town : null,
      survival: survival,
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
    _peer?.close();
    _peer = null;
    _menu.pauseStopsEngine = true;
  }

  /// Starts a duel against a player on another device. [seed] comes from
  /// the host's code, so both ends build the same arena; the host plays on
  /// the left.
  void startOnlineMatch(PeerTransport transport,
      {required bool asHost, required int seed}) {
    stopMatch();

    // The host is the drifter on the left, the guest the outlaw on the
    // right, on both screens. Each end drives its own player and watches
    // the other through the channel.
    final hostPlayer = asHost
        ? Player.createFirst()
        : Player(KeyBindingSet.none(), PlayerAnimationSet.of(Fighter.drifter),
            label: '1', isRemote: true);
    final guestPlayer = asHost
        ? Player(KeyBindingSet.none(), PlayerAnimationSet.of(Fighter.outlaw),
            label: '2', isRemote: true)
        : Player.createSecond();
    final leftTeam = {hostPlayer};
    final rightTeam = {guestPlayer};
    final local = asHost ? hostPlayer : guestPlayer;
    final remote = asHost ? guestPlayer : hostPlayer;

    final driver = NetDriver(remote);
    remote.add(driver);
    local.add(NetReporter(local, transport));
    transport.onMessage = (text) {
      final message = OnlineMessage.decode(text);
      if (message != null) {
        driver.apply(message);
      }
    };
    transport.onClose = () {
      // The other end is gone: back to the lobby, whatever was on screen.
      _peer = null;
      _menu.openLobby();
    };
    _peer = transport;

    final random = Random(seed);
    final match = Match(
      leftTeam,
      rightTeam,
      onFinish: _onMatchFinished,
      sideReserve: isTouchDevice ? TouchControls.sideReserve : 0,
      random: random,
    );
    _match = match;
    add(match);

    if (isTouchDevice) {
      final controls = TouchControls(local, onPause: _menu.togglePause);
      _touchControls = controls;
      add(controls);
    }

    // The other player plays on while this one reads the pause menu.
    _menu.pauseStopsEngine = false;

    // The online lobby's text fields held the keyboard focus until now.
    focusNode.requestFocus();

    audio.playMusic(Music.match);
  }

  void _onMatchFinished() {
    audio.playMusic(Music.lobby);
    _menu.openEndGameMenu();
  }

  Bot _createBot(Fighter fighter, {required Set<Player> targets}) =>
      Bot(PlayerAnimationSet.of(fighter), targets: targets);
}
