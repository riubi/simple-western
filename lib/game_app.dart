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
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/net_sync.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/online_session.dart';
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

  /// The online session stays open between rounds, so a rematch doesn't
  /// swap the codes again.
  OnlineSession? _session;
  MatchSetup? _onlineSetup;
  final Map<int, NetDriver> _drivers = {};

  /// The running match's teams and waves, kept for the game over screen.
  Set<Player> _leftTeam = {};
  Set<Player> _rightTeam = {};
  Survival? _survival;

  GameApp({bool? isTouchDevice})
      : isTouchDevice = isTouchDevice ?? Platforms.isTouchDevice();

  /// Whether the game is paused with its menu open, rather than over or in
  /// the lobby.
  bool get isPauseMenuOpen => _menu.isPauseOpen;

  @override
  Future<void> onLoad() async {
    _menu = Menu(
      audio: audio,
      isTouchDevice: isTouchDevice,
      onStart: startMatch,
      onStop: stopMatch,
      onStartCustom: startCustomMatch,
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
    _leftTeam = leftTeam;
    _rightTeam = rightTeam;
    _survival = survival;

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

    _menu.rematch = () => startMatch(mode);

    audio.playMusic(Music.match);
  }

  /// Starts an offline match from the setup the play menu put together.
  void startCustomMatch(MatchSetup setup) {
    stopMatch();
    _startSetup(setup, myDriver: MatchSetup.hostDriver);
    _menu.rematch = () => startCustomMatch(setup.withSeed(_newSeed()));
  }

  /// Starts an online match from the setup the host put together.
  void startOnlineMatch(OnlineSession session, MatchSetup setup) {
    _teardownMatch();
    _session = session;
    _onlineSetup = setup;
    _wireSession(session);

    _startSetup(setup, myDriver: session.myDriver, session: session);

    // The other players play on while this one reads the pause menu.
    _menu
      ..pauseStopsEngine = false
      ..inOnlineGame = true
      ..waitingForHost = !session.isHost
      ..rematch = session.isHost ? _rematchOnline : null;

    // The online lobby's text fields held the keyboard focus until now.
    focusNode.requestFocus();
  }

  /// The same roster on a fresh arena, over the same channels.
  void _rematchOnline() {
    final (session, setup) = (_session, _onlineSetup);
    if (session == null || setup == null) {
      return;
    }

    final next = setup.withSeed(_newSeed());
    session.send(OnlineMessage.encodeRematch(next.seed));
    _restartOnlineRound(next);
  }

  /// Builds the next round over the open session: on this device from the
  /// host's rematch, or on a guest's from its message.
  void _restartOnlineRound(MatchSetup setup) {
    final session = _session;
    if (session == null) {
      return;
    }

    _teardownMatch();
    _onlineSetup = setup;
    _startSetup(setup, myDriver: session.myDriver, session: session);
    _menu.resumeMatch();
  }

  void _wireSession(OnlineSession session) {
    session.onMessage = (message) {
      switch (message) {
        case RematchMessage(:final seed):
          final setup = _onlineSetup;
          if (setup != null) {
            _restartOnlineRound(setup.withSeed(seed));
          }
        case SnapshotMessage(:final player) ||
              ShootMessage(:final player) ||
              HpMessage(:final player):
          _drivers[player]?.apply(message);
        // The survival's waves are the host's alone.
        case SpawnMessage(:final id, :final fighter, :final x, :final y)
            when !session.isHost:
          _spawnRemoteBandit(id, fighter, x, y);
        case WaveMessage() when !session.isHost:
          _survival?.applyWave(message);
        default:
      }
    };
    session.onClosed = () {
      // Guest only: the host is gone, so the game is.
      if (_session == session) {
        _menu.openLobby();
      }
    };
  }

  /// Builds a match from a roster: the fighters this device drives get the
  /// keyboard or the touch controls, the rest are figures the other devices
  /// drive. A survival puts everyone in the left team; the host runs the
  /// bandit waves for everyone.
  void _startSetup(MatchSetup setup,
      {required String myDriver, OnlineSession? session}) {
    final isHost = session?.isHost ?? true;
    final leftTeam = <Player>{};
    final rightTeam = <Player>{};
    var localHumans = 0;
    final localPlayers = <Player>[];
    Player? firstLocal;

    // The bots come last: they aim at the enemy team, which has to be
    // there already.
    final botEntries = <RosterEntry>[];
    for (final entry in setup.roster) {
      if (entry.driver == MatchSetup.botDriver && isHost) {
        botEntries.add(entry);
        continue;
      }

      final Player player;
      if (entry.driver == myDriver) {
        localHumans++;
        player = Player(
            _keySetFor(localHumans), PlayerAnimationSet.of(entry.fighter),
            label: '$localHumans');
        firstLocal ??= player;
        localPlayers.add(player);
        if (session != null) {
          player.add(NetReporter(player, entry.id, session.send));
        }
      } else {
        // Another device's fighter, or the host's bot on a guest's screen.
        player = Player(
            KeyBindingSet.none(), PlayerAnimationSet.of(entry.fighter),
            label: '${entry.id + 1}', isRemote: true);
        final driver = NetDriver(player);
        _drivers[entry.id] = driver;
        player.add(driver);
      }
      (setup.survival || entry.team == 0 ? leftTeam : rightTeam).add(player);
    }

    for (final entry in botEntries) {
      final team = setup.survival ? 0 : entry.team;
      final bot = Bot(PlayerAnimationSet.of(entry.fighter),
          targets: team == 0 ? rightTeam : leftTeam);
      // Offline there is no one to report the bot to.
      if (session != null) {
        bot.add(NetReporter(bot, entry.id, session.send));
      }
      (team == 0 ? leftTeam : rightTeam).add(bot);
    }

    final survival = setup.survival
        ? Survival(leftTeam, session: session, localPlayers: localPlayers)
        : null;

    final match = Match(
      leftTeam,
      rightTeam,
      onFinish: _onMatchFinished,
      sideReserve: isTouchDevice ? TouchControls.sideReserve : 0,
      map: survival != null ? BattleMap.town : null,
      random: Random(setup.seed),
      survival: survival,
    );
    _leftTeam = leftTeam;
    _rightTeam = rightTeam;
    _survival = survival;
    _match = match;
    add(match);

    if (isTouchDevice && firstLocal != null) {
      final controls = TouchControls(firstLocal, onPause: _menu.togglePause);
      _touchControls = controls;
      add(controls);
    }

    audio.playMusic(Music.match);
  }

  /// A survival bandit the host brought in, as a figure its messages drive.
  void _spawnRemoteBandit(int id, Fighter fighter, double x, double y) {
    final match = _match;
    if (match == null || _drivers.containsKey(id)) {
      return;
    }

    final bandit = Player(KeyBindingSet.none(), PlayerAnimationSet.of(fighter),
        isRemote: true);
    final driver = NetDriver(bandit);
    _drivers[id] = driver;
    bandit.add(driver);
    // The host clears its bandit away when it falls; the reported death
    // does the same here, so the arena doesn't fill up with bodies.
    bandit.addEliminationListener(() {
      _drivers.remove(id);
      _match?.battle.clearAway(bandit);
    });
    match.bringIn(bandit, Vector2(x, y));
  }

  void stopMatch() {
    _teardownMatch();
    _session?.close();
    _session = null;
    _onlineSetup = null;
    _menu
      ..pauseStopsEngine = true
      ..inOnlineGame = false
      ..waitingForHost = false
      ..rematch = null;
  }

  /// Removes the match and its controls, but keeps the online session.
  void _teardownMatch() {
    _match?.removeFromParent();
    _touchControls?.removeFromParent();
    _match = null;
    _touchControls = null;
    _drivers.clear();
    _leftTeam = {};
    _rightTeam = {};
    _survival = null;
  }

  static KeyBindingSet _keySetFor(int localHuman) =>
      KeyBindingSet.forLocal(localHuman);

  static int _newSeed() => Random().nextInt(1 << 31);

  void _onMatchFinished() {
    audio.playMusic(Music.lobby);
    _menu.openEndGameMenu(title: _resultTitle(), subtitle: _resultSubtitle());
  }

  /// How the finished game went for the people on this device.
  String _resultTitle() {
    // The waves never run out; falling is the only way a survival ends.
    if (_survival != null) {
      return 'GAME OVER';
    }

    final leftFallen = _leftTeam.every((player) => player.eliminated);
    final rightFallen = _rightTeam.every((player) => player.eliminated);
    final localTeams = <int>{
      for (final (team, player) in [
        ..._leftTeam.map((player) => (0, player)),
        ..._rightTeam.map((player) => (1, player)),
      ])
        if (!player.isRemote && player is! Bot) team,
    };

    // People on this device on both sides: name the side, not the outcome.
    if (localTeams.length != 1) {
      return leftFallen ? 'RIGHT TEAM WINS' : 'LEFT TEAM WINS';
    }
    final localFallen = localTeams.first == 0 ? leftFallen : rightFallen;
    return localFallen ? 'DEFEAT' : 'VICTORY';
  }

  String? _resultSubtitle() {
    final survival = _survival;
    if (survival == null) {
      return null;
    }
    return 'WAVE ${survival.wave} · ${survival.kills} DOWN';
  }

  Bot _createBot(Fighter fighter, {required Set<Player> targets}) =>
      Bot(PlayerAnimationSet.of(fighter), targets: targets);
}
