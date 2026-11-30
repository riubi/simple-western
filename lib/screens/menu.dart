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

  /// Riders at sundown, at the size it is drawn.
  static const _creditsImage = AssetImage('assets/images/ui/credits.gif');
  static const _creditsSize = Size(700, 121);
  static const double _creditsFrameWidth = 2.0;
  static const double _creditsGap = 24.0;
  static const double _contactFontSize = 18.0;

  /// The build's label in the lobby's corner: small and dim.
  static const double _buildLabelSize = 11.0;
  static const double _buildLabelGap = 8.0;
  static const double _buildLabelOpacity = .6;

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
  final void Function() _onStop;
  final void Function(MatchSetup setup) _onStartCustom;
  final void Function(OnlineSession session, MatchSetup setup) _onStartOnline;

  bool _guideSeen = false;
  bool _canPause = false;

  /// An online match can't pause: the other players play on.
  bool pauseStopsEngine = true;

  /// Restarts the finished game as it was. Null for an online guest: the
  /// host restarts the rounds.
  void Function()? rematch;

  /// The game over menu waits for the host instead of offering a rematch.
  bool waitingForHost = false;

  /// An online game's menus don't offer the offline games, which would
  /// quietly drop the session.
  bool inOnlineGame = false;

  String _gameOverTitle = 'Game Over';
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
    // A phone would fetch the credits' picture only as they open and show
    // them without it for a while: it loads with the lobby instead.
    final context = game.buildContext;
    if (context != null) {
      unawaited(precacheImage(_creditsImage, context));
    }

    // A page opened by an invite link goes straight to the online lobby.
    if (InviteLink.pendingCode != null) {
      _openOverlay(_online);
    } else {
      openLobby();
    }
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

  Widget _buildLobby(BuildContext context, Game game) => Stack(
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
      );

  Widget _buildPlay(BuildContext context, Game game) => PlayMenu(
        isTouchDevice: _isTouchDevice,
        audio: _audio,
        onStart: _startCustom,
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
      );

  Widget _buildCredits(BuildContext context, Game game) => GameMenu(
        title: 'CREDITS',
        audio: _audio,
        header: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: _creditsGap),
              decoration: BoxDecoration(
                border: Border.all(
                    color: GameMenu.frameColor, width: _creditsFrameWidth),
              ),
              // Sized ahead, so the lines under it stay put while it loads.
              child: Image(
                image: _creditsImage,
                width: _creditsSize.width,
                height: _creditsSize.height,
                fit: BoxFit.cover,
              ),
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
        isTouchDevice: _isTouchDevice,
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
