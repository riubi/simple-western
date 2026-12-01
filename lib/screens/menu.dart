import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/config/build_info.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/online/invite_link.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_session.dart';
import 'package:simple_western/screens/credits_screen.dart';
import 'package:simple_western/screens/guide_screen.dart';
import 'package:simple_western/screens/online_menu.dart';
import 'package:simple_western/screens/play_menu.dart';
import 'package:simple_western/screens/splash_screen.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/menu_backdrop.dart';

/// Shows the Flutter overlays (intro, lobby, play setup, pause, game over,
/// options, credits, guide and the online lobby) and pauses the game while
/// they are open.
class Menu extends Component with HasGameReference, KeyboardHandler {
  static const _intro = 'IntroScreen';
  static const _lobby = 'LobbyMenu';
  static const _play = 'PlayMenu';
  static const _pause = 'PauseMenu';
  static const _gameOver = 'GameOver';
  static const _options = 'Options';
  static const _credits = 'Credits';
  static const _guide = 'GuideScreen';
  static const _online = 'OnlineGame';

  static const _logoAsset = 'assets/images/ui/logo.png';

  /// How dark the intro goes over the scenery, so its prompt reads.
  static const _introDim = Color(0x80000000);

  /// The build's label in the lobby's corner: small and dim.
  static const double _buildLabelSize = 11.0;
  static const double _buildLabelGap = 8.0;
  static const double _buildLabelOpacity = .6;

  final GameAudio _audio;
  final bool _isTouchDevice;
  final void Function() _onStop;
  final void Function(MatchSetup setup) _onStartCustom;
  final void Function(OnlineSession session, MatchSetup setup) _onStartOnline;

  bool _guideSeen = false;
  bool _canPause = false;

  /// An online match can't pause: the other players play on.
  bool pauseStopsEngine = true;

  /// Restarts the game as it was, on a fresh arena, finished or not. An
  /// online guest asks the host, who restarts the round for everyone.
  void Function()? rematch;

  /// An online guest's rematch only asks the host: its menu stays up until
  /// the host's next round comes.
  bool waitingForHost = false;

  /// An online game's menus don't offer the offline games, which would
  /// quietly drop the session.
  bool inOnlineGame = false;

  String _gameOverTitle = 'Game Over';
  Color? _gameOverColor;
  String? _gameOverSubtitle;

  Menu({
    required GameAudio audio,
    required bool isTouchDevice,
    required void Function() onStop,
    required void Function(MatchSetup setup) onStartCustom,
    required void Function(OnlineSession session, MatchSetup setup)
        onStartOnline,
  })  : _audio = audio,
        _isTouchDevice = isTouchDevice,
        _onStop = onStop,
        _onStartCustom = onStartCustom,
        _onStartOnline = onStartOnline;

  @override
  FutureOr<void> onLoad() {
    final overlays = {
      _intro: _buildIntro,
      _lobby: _buildLobby,
      _play: _buildPlay,
      _pause: _buildPause,
      _gameOver: _buildGameOver,
      _options: _buildOptions,
      _credits: _buildCredits,
      _guide: _buildGuide,
      _online: _buildOnline,
    };

    overlays.forEach(game.overlays.addEntry);

    _openOverlay(_intro);

    return super.onLoad();
  }

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    // A held key repeats as KeyRepeatEvent: toggle once, on the press itself.
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      togglePause();
    }
    return true;
  }

  bool get isPauseOpen => game.overlays.isActive(_pause);

  void togglePause() {
    if (!_canPause) {
      return;
    }

    if (isPauseOpen) {
      _closeOverlay();
    } else {
      // The game stops one frame later, so the last frame it draws, which
      // stays under the menu, has no score or other things shown only in
      // play. An online match doesn't stop at all: the other players play
      // on.
      game.overlays
        ..clear()
        ..add(_pause);
      if (pauseStopsEngine) {
        game.add(_PauseAtNextFrame(() => isPauseOpen));
      }
    }
  }

  void openLobby() {
    _canPause = false;
    _onStop();
    _openOverlay(_lobby);
    game.resumeEngine();
  }

  /// Shows how the game went: [title] in [titleColor], if given.
  void openEndGameMenu(
      {String title = 'Game Over', Color? titleColor, String? subtitle}) {
    _canPause = false;
    _gameOverTitle = title;
    _gameOverColor = titleColor;
    _gameOverSubtitle = subtitle;
    _openOverlay(_gameOver);
  }

  /// Closes whatever overlay is up and goes back to play: the app started
  /// the next round, as the host's rematch does on every screen.
  void resumeMatch() {
    _canPause = true;
    _closeOverlay();
  }

  void _startCustom(MatchSetup setup) {
    _canPause = true;
    _closeOverlay();
    _onStartCustom(setup);
    _showGuideOnce();
  }

  /// No guide here: it would stop this screen while the others play on.
  void _startOnline(OnlineSession session, MatchSetup setup) {
    _canPause = true;
    _closeOverlay();
    _onStartOnline(session, setup);
  }

  void _showGuideOnce() {
    if (!_guideSeen) {
      _guideSeen = true;
      _openOverlay(_guide);
    }
  }

  void _rematch() {
    final again = rematch;
    if (again == null) {
      return;
    }

    // A guest's menu stays up until the host's next round comes.
    if (!waitingForHost) {
      _canPause = true;
      _closeOverlay();
    }
    again();
  }

  void _onIntroDismissed() {
    // A phone would fetch the credits' picture only as they open and show
    // them without it for a while: it loads with the lobby instead.
    final context = game.buildContext;
    if (context != null) {
      unawaited(precacheImage(CreditsScreen.picture, context));
    }

    // A page opened by an invite link goes straight to the online lobby.
    if (InviteLink.pendingCode != null) {
      _openOverlay(_online);
    } else {
      openLobby();
    }
    _audio.playMusic(Music.intro);
  }

  /// Opens [overlay], stopping the game under it, unless it is an online
  /// match, which plays on for the others.
  void _openOverlay(String overlay) {
    game.overlays.clear();
    game.overlays.add(overlay);
    if (pauseStopsEngine) {
      game.pauseEngine();
    }
  }

  void _closeOverlay() {
    game.overlays.clear();
    game.resumeEngine();

    // Overlays take the keyboard focus; the game wants it back.
    (game as GameApp).focusNode.requestFocus();
  }

  /// [menu] over the lobby's scenery, unless a match is under it.
  Widget _onScenery(Widget menu) =>
      (game as GameApp).hasMatch ? menu : MenuBackdrop(child: menu);

  Widget _buildIntro(BuildContext context, Game game) => _onScenery(Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: _introDim)),
          SplashScreen(
            onDismiss: _onIntroDismissed,
            isTouchDevice: _isTouchDevice,
          ),
        ],
      ));

  Widget _buildLobby(BuildContext context, Game game) => _onScenery(Stack(
        children: [
          GameMenu(
            header: Image.asset(_logoAsset, width: 600),
            audio: _audio,
            buttons: {
              'PLAY': () => _openOverlay(_play),
              // WebRTC runs in browsers only; native builds don't get the
              // game.
              if (kIsWeb) 'ONLINE GAME': () => _openOverlay(_online),
              'OPTIONS': () => _openOverlay(_options),
              'CREDITS': () => _openOverlay(_credits),
            },
          ),
          // Out of the way in a corner, the build this is.
          const SafeArea(
            child: Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: EdgeInsets.all(_buildLabelGap),
                child: Opacity(
                  opacity: _buildLabelOpacity,
                  child: GameText(BuildInfo.label,
                      fontSize: _buildLabelSize, fontFamily: null),
                ),
              ),
            ),
          ),
        ],
      ));

  Widget _buildPlay(BuildContext context, Game game) => _onScenery(PlayMenu(
        isTouchDevice: _isTouchDevice,
        audio: _audio,
        onStart: _startCustom,
        onBack: () => _openOverlay(_lobby),
      ));

  Widget _buildPause(BuildContext context, Game game) => GameMenu(
        title: 'PAUSED',
        audio: _audio,
        buttons: {
          'RESUME': togglePause,
          if (rematch != null) 'REMATCH': _rematch,
          // An offline game would quietly drop the online session.
          if (!inOnlineGame) 'PLAY': () => _openOverlay(_play),
          'CONTROLS': () => _openOverlay(_guide),
          'TO LOBBY': openLobby,
        },
      );

  Widget _buildGameOver(BuildContext context, Game game) => GameMenu(
        title: _gameOverTitle,
        titleColor: _gameOverColor,
        audio: _audio,
        content: [
          if (_gameOverSubtitle != null)
            GameText(_gameOverSubtitle!, fontSize: 14),
        ],
        buttons: {
          if (rematch != null) 'REMATCH': _rematch,
          if (!inOnlineGame) 'PLAY': () => _openOverlay(_play),
          'TO LOBBY': openLobby,
        },
      );

  Widget _buildOptions(BuildContext context, Game game) => _onScenery(GameMenu(
        title: 'OPTIONS',
        audio: _audio,
        buttons: {
          _audio.isMusicEnabled ? 'MUSIC: ON' : 'MUSIC: OFF': () {
            _audio.toggleMusic();
            _openOverlay(_options);
          },
          _audio.isSoundEnabled ? 'SOUND: ON' : 'SOUND: OFF': () {
            _audio.toggleSound();
            _openOverlay(_options);
          },
          'BACK': () => _openOverlay(_lobby),
        },
      ));

  Widget _buildCredits(BuildContext context, Game game) =>
      _onScenery(CreditsScreen(
        audio: _audio,
        onBack: () => _openOverlay(_lobby),
      ));

  Widget _buildGuide(BuildContext context, Game game) => GuideScreen(
        onDismiss: _closeOverlay,
        isTouchDevice: _isTouchDevice,
      );

  Widget _buildOnline(BuildContext context, Game game) => _onScenery(OnlineMenu(
        isTouchDevice: _isTouchDevice,
        onStart: _startOnline,
        onBack: () => _openOverlay(_lobby),
      ));
}

/// Pauses the game at its next update, if [_stillWanted] then, and goes.
/// The frame drawn after that update is the last one before the pause.
class _PauseAtNextFrame extends Component with HasGameReference {
  final bool Function() _stillWanted;

  _PauseAtNextFrame(this._stillWanted);

  @override
  void update(double dt) {
    if (_stillWanted()) {
      game.pauseEngine();
    }
    removeFromParent();
  }
}
