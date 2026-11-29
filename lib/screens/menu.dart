import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/config/game_mode.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_session.dart';
import 'package:simple_western/screens/guide_screen.dart';
import 'package:simple_western/screens/online_menu.dart';
import 'package:simple_western/screens/play_menu.dart';
import 'package:simple_western/screens/splash_screen.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:url_launcher/url_launcher.dart';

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
  static const _creditsAsset = 'assets/images/ui/credits.gif';
  static const double _creditsWidth = 700.0;
  static const double _creditsPadding = 60.0;
  static const double _contactFontSize = 18.0;

  static const _authorLinks = [
    ('LinkedIn', 'https://www.linkedin.com/in/ruslan-papina/'),
    ('Github', 'https://github.com/riubi/simple-western'),
  ];

  static const _assetLinks = [
    ('@dara90', 'https://www.fiverr.com/dara90'),
    ('@surajrenuka', 'https://www.fiverr.com/surajrenuka'),
  ];

  final GameAudio _audio;
  final bool _isTouchDevice;
  final void Function(GameMode mode) _onStart;
  final void Function() _onStop;
  final void Function(MatchSetup setup) _onStartCustom;
  final void Function(OnlineSession session, MatchSetup setup) _onStartOnline;

  bool _guideSeen = false;
  bool _canPause = false;

  /// Whether the pause menu stops the game. An online match can't pause:
  /// the other players play on.
  bool pauseStopsEngine = true;

  /// Restarts the finished game as it was. Set by the app for every game
  /// but an online guest's, where the host restarts the rounds.
  void Function()? rematch;

  /// Whether the finished game is an online one this device doesn't host:
  /// the game over menu waits for the host instead of offering a rematch.
  bool waitingForHost = false;

  /// Whether the running game is an online one: its menus don't offer the
  /// offline games, which would quietly drop the session.
  bool inOnlineGame = false;

  /// How the finished game went, shown on the game over screen.
  String _gameOverTitle = 'Game Over';
  String? _gameOverSubtitle;

  Menu({
    required GameAudio audio,
    required bool isTouchDevice,
    required void Function(GameMode mode) onStart,
    required void Function() onStop,
    required void Function(MatchSetup setup) onStartCustom,
    required void Function(OnlineSession session, MatchSetup setup)
        onStartOnline,
  })  : _audio = audio,
        _isTouchDevice = isTouchDevice,
        _onStart = onStart,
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

  void openEndGameMenu({String title = 'Game Over', String? subtitle}) {
    _canPause = false;
    _gameOverTitle = title;
    _gameOverSubtitle = subtitle;
    _openOverlay(_gameOver);
  }

  /// Closes whatever overlay is up and goes back to play: the app started
  /// the next round, as the host's rematch does on every screen.
  void resumeMatch() {
    _canPause = true;
    _closeOverlay();
  }

  void _startSurvival(int players) {
    _canPause = true;
    _closeOverlay();
    _onStart(players == 2 ? GameMode.survivalCoop : GameMode.survival);
    _showGuideOnce();
  }

  void _startCustom(MatchSetup setup) {
    _canPause = true;
    _closeOverlay();
    _onStartCustom(setup);
    _showGuideOnce();
  }

  void _startOnline(OnlineSession session, MatchSetup setup) {
    _canPause = true;
    _closeOverlay();
    _onStartOnline(session, setup);
    _showGuideOnce();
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

    _canPause = true;
    _closeOverlay();
    again();
  }

  void _onIntroDismissed() {
    openLobby();
    _audio.playMusic(Music.intro);
  }

  void _openOverlay(String overlay) {
    game.overlays.clear();
    game.overlays.add(overlay);
    game.pauseEngine();
  }

  void _closeOverlay() {
    game.overlays.clear();
    game.resumeEngine();

    // Overlays take the keyboard focus; the game wants it back.
    (game as GameApp).focusNode.requestFocus();
  }

  Widget _buildIntro(BuildContext context, Game game) => SplashScreen(
        onDismiss: _onIntroDismissed,
        isTouchDevice: _isTouchDevice,
      );

  Widget _buildLobby(BuildContext context, Game game) => GameMenu(
        header: Image.asset(_logoAsset, width: 600),
        audio: _audio,
        buttons: {
          'PLAY': () => _openOverlay(_play),
          // WebRTC runs in browsers only; native builds don't get the game.
          if (kIsWeb) 'ONLINE GAME': () => _openOverlay(_online),
          'OPTIONS': () => _openOverlay(_options),
          'CREDITS': () => _openOverlay(_credits),
        },
      );

  Widget _buildPlay(BuildContext context, Game game) => PlayMenu(
        isTouchDevice: _isTouchDevice,
        audio: _audio,
        onStartDuel: _startCustom,
        onStartSurvival: _startSurvival,
        onBack: () => _openOverlay(_lobby),
      );

  Widget _buildPause(BuildContext context, Game game) => GameMenu(
        title: 'PAUSED',
        audio: _audio,
        buttons: {
          'RESUME': togglePause,
          // An offline game would quietly drop the online session.
          if (!inOnlineGame) 'PLAY': () => _openOverlay(_play),
          'Control Guide': () => _openOverlay(_guide),
          'TO LOBBY': openLobby,
        },
      );

  Widget _buildGameOver(BuildContext context, Game game) => GameMenu(
        title: _gameOverTitle,
        audio: _audio,
        content: [
          if (_gameOverSubtitle != null)
            GameText(_gameOverSubtitle!, fontSize: 14),
          if (waitingForHost)
            const GameText('The host picks the next round.', fontSize: 14),
        ],
        buttons: {
          if (rematch != null) 'REMATCH': _rematch,
          if (!inOnlineGame) 'PLAY': () => _openOverlay(_play),
          'TO LOBBY': openLobby,
        },
      );

  Widget _buildOptions(BuildContext context, Game game) => GameMenu(
        title: 'OPTIONS',
        audio: _audio,
        buttons: {
          _audio.isEnabled ? 'DISABLE AUDIO' : 'ENABLE AUDIO': () {
            _audio.toggle();
            _openOverlay(_options);
          },
          'BACK': () => _openOverlay(_lobby),
        },
      );

  Widget _buildCredits(BuildContext context, Game game) => GameMenu(
        title: 'CREDITS',
        audio: _audio,
        header: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(_creditsPadding),
              child: Image.asset(_creditsAsset, width: _creditsWidth),
            ),
            _contactText('Created by: Papina Ruslan'),
            _linkLine('Contacts: ', _authorLinks),
            _linkLine('Assets created by: ', _assetLinks),
          ],
        ),
        buttons: {'BACK': () => _openOverlay(_lobby)},
      );

  Widget _buildGuide(BuildContext context, Game game) => GuideScreen(
        onDismiss: _closeOverlay,
        isTouchDevice: _isTouchDevice,
      );

  Widget _buildOnline(BuildContext context, Game game) => OnlineMenu(
        onStart: _startOnline,
        onBack: () => _openOverlay(_lobby),
      );

  Widget _contactText(String text) =>
      GameText(text, fontSize: _contactFontSize, fontFamily: null);

  Widget _linkLine(String title, List<(String, String)> links) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _contactText(title),
          for (final (index, (label, url)) in links.indexed) ...[
            if (index > 0) _contactText(', '),
            TapText(
              label,
              isTitle: true,
              fontSize: _contactFontSize,
              fontFamily: null,
              onTap: () => unawaited(_openUrl(url)),
            ),
          ],
        ],
      );

  static Future<void> _openUrl(String link) async {
    final url = Uri.parse(link);
    if (!await launchUrl(url)) {
      debugPrint('Could not launch $url');
    }
  }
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
