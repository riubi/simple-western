import 'dart:math';

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/platforms.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/entity/bot.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/touch_controls.dart';
import 'package:simple_western/object/railroad.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/net_sync.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/online_session.dart';
import 'package:simple_western/config/setting.dart';
import 'package:simple_western/scene/match.dart';
import 'package:simple_western/scene/survival.dart';
import 'package:simple_western/screens/menu.dart';

class GameApp extends FlameGame with HasKeyboardHandlerComponents {
  /// The colour a win is told in.
  static const _victoryColor = Color(0xFFE8B84A);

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
  Map<Team, Set<Player>> _teams = const {};
  Survival? _survival;

  GameApp({bool? isTouchDevice})
      : isTouchDevice = isTouchDevice ?? Platforms.isTouchDevice();

  /// Whether the game is paused with its menu open, rather than over or in
  /// the lobby.
  bool get isPauseMenuOpen => _menu.isPauseOpen;

  /// Whether a match is on, or over but still on the screen under its menu.
  bool get hasMatch => _match != null;

  @override
  Future<void> onLoad() async {
    _menu = Menu(
      audio: audio,
      isTouchDevice: isTouchDevice,
      onStop: stopMatch,
      onStartCustom: startCustomMatch,
      onStartOnline: startOnlineMatch,
    );
    add(_menu);

    await audio.preload();

    await super.onLoad();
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
      ..waitingForHost = !session.isHost
      ..rematch = session.isHost
          ? _rematchOnline
          : () => session.send(OnlineMessage.encodeRematchRequest(
              _onlineSetup?.seed ?? setup.seed));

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
        // A guest asks for a rematch; the host starts it for everyone.
        // Both may have asked at once: one new round, not two.
        case RematchRequestMessage(:final seed)
            when session.isHost && seed == _onlineSetup?.seed:
          _rematchOnline();
        case RematchMessage(:final seed):
          final setup = _onlineSetup;
          if (setup != null) {
            _restartOnlineRound(setup.withSeed(seed));
          }
        case PlayerMessage(:final player):
          _drivers[player]?.apply(message);
        // The survival's waves are the host's alone.
        case SpawnMessage() when !session.isHost:
          _spawnRemoteBandit(message);
        case WaveMessage() when !session.isHost:
          _survival?.applyWave(message);
        case ClockMessage(:final time) when !session.isHost:
          _match?.battle.children
              .whereType<Railroad>()
              .firstOrNull
              ?.syncClock(time);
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
    final teams = {for (final team in Team.values) team: <Player>{}};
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

      final team = setup.teamOf(entry);
      final Player player;
      if (entry.driver == myDriver) {
        localHumans++;
        player = Player(
            KeyBindingSet.forLocal(localHumans), _animationSetOf(entry, team),
            label: '$localHumans');
        firstLocal ??= player;
        localPlayers.add(player);
        if (session != null) {
          player.add(NetReporter(player, entry.id, session.send));
        }
      } else {
        // Another device's fighter, or the host's bot on a guest's screen.
        player = Player(KeyBindingSet.none(), _animationSetOf(entry, team),
            label: '${entry.id + 1}',
            isRemote: true,
            carriesDynamite: entry.driver != MatchSetup.botDriver);
        final driver = NetDriver(player);
        _drivers[entry.id] = driver;
        player.add(driver);
      }
      teams[team]!.add(player);
    }

    for (final entry in botEntries) {
      final team = setup.teamOf(entry);
      final bot =
          Bot(_animationSetOf(entry, team), targets: teams[team.opponent]!);
      // Offline there is no one to report the bot to.
      if (session != null) {
        bot.add(NetReporter(bot, entry.id, session.send));
      }
      teams[team]!.add(bot);
      // The host drives its bots, so it breathes them back between waves.
      localPlayers.add(bot);
    }

    final survival = setup.survival
        ? Survival(teams[Team.left]!,
            session: session, localPlayers: localPlayers)
        : null;

    final match = Match(
      teams[Team.left]!,
      teams[Team.right]!,
      onFinish: _onMatchFinished,
      sideReserve: isTouchDevice ? TouchControls.sideReserve : 0,
      setting: survival != null ? Setting.town : null,
      random: Random(setup.seed),
      survival: survival,
      night: setup.night,
    );
    _teams = teams;
    _survival = survival;
    _match = match;
    add(match);
    // The host's railroad clock sets the others', so the trains run alike.
    if (session != null && isHost) {
      match.battle.add(NetClock(session.send));
    }

    if (isTouchDevice && firstLocal != null) {
      final controls = TouchControls(firstLocal, onPause: _menu.togglePause);
      _touchControls = controls;
      add(controls);
    }

    audio.playMusic(Music.match);
  }

  static PlayerAnimationSet _animationSetOf(RosterEntry entry, Team team) =>
      PlayerAnimationSet.of(entry.fighter, team: team, weapon: entry.weapon);

  /// A survival bandit the host brought in, as a figure its messages drive:
  /// as tough as the host's, with its gun, so its shots fly as they do
  /// there.
  void _spawnRemoteBandit(SpawnMessage spawn) {
    final match = _match;
    final id = spawn.id;
    if (match == null || _drivers.containsKey(id)) {
      return;
    }

    final bandit = Player(
        KeyBindingSet.none(),
        PlayerAnimationSet.of(spawn.fighter,
            team: Survival.banditTeam, weapon: spawn.weapon),
        isRemote: true,
        maxHp: spawn.hp,
        label: Survival.labelOf(boss: spawn.isBoss),
        carriesDynamite: false);
    final driver = NetDriver(bandit);
    _drivers[id] = driver;
    bandit.add(driver);
    // The host clears its bandit away when it falls; the reported death
    // does the same here, so the arena doesn't fill up with bodies.
    bandit.addEliminationListener(() {
      _drivers.remove(id);
      _match?.battle.clearAway(bandit);
    });
    match.bringIn(bandit, Vector2(spawn.x, spawn.y));
    Survival.greet(bandit, spawn.phrase);
  }

  void stopMatch() {
    _teardownMatch();
    _session?.close();
    _session = null;
    _onlineSetup = null;
    _menu
      ..pauseStopsEngine = true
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
    _teams = const {};
    _survival = null;
  }

  static int _newSeed() => Random().nextInt(1 << 31);

  void _onMatchFinished() {
    audio.playMusic(Music.lobby);
    final (title, color) = _result();
    _menu.openEndGameMenu(
        title: title, titleColor: color, subtitle: _resultSubtitle());
  }

  /// How the finished game went for the people on this device, and the
  /// colour to tell it in, if not the title's own.
  (String, Color?) _result() {
    // The waves never run out; falling is the only way a survival ends.
    if (_survival != null) {
      return ('GAME OVER', null);
    }

    bool fallen(Team team) =>
        _teams[team]!.every((player) => player.eliminated);
    final localTeams = {
      for (final MapEntry(key: team, value: players) in _teams.entries)
        if (players.any((player) => !player.isRemote && player is! Bot)) team,
    };

    // People on this device on both sides: name the side, not the outcome.
    if (localTeams.length != 1) {
      final winner = fallen(Team.left) ? Team.right : Team.left;
      return ('${winner.title} WINS', winner.color);
    }
    return fallen(localTeams.single)
        ? ('DEFEAT', null)
        : ('VICTORY', _victoryColor);
  }

  String? _resultSubtitle() {
    final survival = _survival;
    if (survival == null) {
      return null;
    }
    return 'WAVE ${survival.wave} · ${survival.kills} DOWN';
  }
}
