import 'dart:async';

import 'package:flame/extensions.dart';
import 'package:flutter/material.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/config/build_info.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/interface/game_text_style.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/sheet_frame.dart';
import 'package:url_launcher/url_launcher.dart';

/// Who made the game: riders at sundown in a frame, a fighter running
/// along under them, and who made what, each part coming in after the
/// other, with links to the people.
class CreditsScreen extends StatefulWidget {
  /// Riders at sundown, at the size it is drawn. It loads with the lobby,
  /// so the credits never open without it.
  static const picture = AssetImage('assets/images/ui/credits.gif');
  static const _pictureSize = Size(700, 121);

  static const _author = 'Papina Ruslan';
  static const _authorLinks = [
    ('LinkedIn', 'https://www.linkedin.com/in/ruslan-papina/'),
    ('GitHub', 'https://github.com/riubi/simple-western'),
  ];
  static const _artists = [
    ('@dara90', 'https://www.fiverr.com/dara90'),
    ('@surajrenuka', 'https://www.fiverr.com/surajrenuka'),
  ];

  final GameAudio audio;
  final VoidCallback onBack;

  const CreditsScreen({
    required this.audio,
    required this.onBack,
    super.key,
  });

  @override
  State<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<CreditsScreen>
    with TickerProviderStateMixin {
  static const _frameWidth = 2.0;
  static const _columnGap = 56.0;
  static const _headingSize = 16.0;
  static const _nameSize = 18.0;
  static const _noteSize = 13.0;

  /// How long the parts take to come in, and how far up they rise.
  static const _revealTime = Duration(milliseconds: 1400);
  static const _rise = 12.0;
  static const _parts = 3;

  /// The runner: who, how big and how fast, in units a second.
  static const _runner = Fighter.drifter;
  static const _runnerScale = 2.0;
  static const _runnerSpeed = 70.0;
  static final _runnerFrame = PlayerAnimationSet.size.toSize();

  late final AnimationController _reveal =
      AnimationController(vsync: this, duration: _revealTime)..forward();

  /// How far in each part is, one after another.
  late final List<CurvedAnimation> _shown = [
    for (var index = 0; index < _parts; index++)
      CurvedAnimation(
        parent: _reveal,
        curve: Interval(index / (_parts + 1), (index + 2) / (_parts + 1),
            curve: Curves.easeOut),
      ),
  ];

  /// Round and round, for the runner.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 10),
  )..repeat();

  @override
  void dispose() {
    for (final shown in _shown) {
      shown.dispose();
    }
    _reveal.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameMenu(
        title: 'CREDITS',
        audio: widget.audio,
        header: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // On a layer of its own: the runner and the picture move, the
            // board does not.
            _part(0, RepaintBoundary(child: _banner())),
            const SizedBox(height: 22),
            _part(
              1,
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _section('GAME BY', [
                    GameText(CreditsScreen._author,
                        fontSize: _nameSize, fontFamily: null),
                    const SizedBox(height: 8),
                    _links(CreditsScreen._authorLinks),
                  ]),
                  const SizedBox(width: _columnGap),
                  _section('ART BY', [
                    _links(CreditsScreen._artists),
                    const SizedBox(height: 6),
                    const GameText('on Fiverr',
                        fontSize: _noteSize, fontFamily: null),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _part(
              2,
              const Column(
                children: [
                  Ornament(),
                  SizedBox(height: 10),
                  GameText('MADE WITH FLUTTER & FLAME', fontSize: _noteSize),
                  GameText('RICOCHETS BY GRANT EVANS, SOUNDBIBLE.COM',
                      fontSize: _noteSize),
                  GameText('THANKS FOR PLAYING!',
                      isTitle: true, fontSize: _headingSize),
                  SizedBox(height: 4),
                  Opacity(
                    opacity: .5,
                    child: GameText(BuildInfo.label,
                        fontSize: 11, fontFamily: null),
                  ),
                ],
              ),
            ),
          ],
        ),
        buttons: {'BACK': widget.onBack},
      );

  /// The [index]th part, fading in and rising into place after the ones
  /// before it.
  Widget _part(int index, Widget child) {
    final shown = _shown[index];
    return AnimatedBuilder(
      animation: shown,
      child: child,
      builder: (context, child) => Opacity(
        opacity: shown.value,
        child: Transform.translate(
          offset: Offset(0, (1 - shown.value) * _rise),
          child: child,
        ),
      ),
    );
  }

  /// The picture in a brass frame, its bottom fading into the board, with
  /// the runner on its ground.
  Widget _banner() {
    const size = CreditsScreen._pictureSize;
    final set = PlayerAnimationSet.of(_runner, team: Team.left);
    final runnerWidth = _runnerFrame.width * _runnerScale;
    return Container(
      padding: const EdgeInsets.all(_frameWidth),
      decoration: BoxDecoration(
        color: GameMenu.outlineColor,
        border: Border.all(color: GameMenu.frameColor, width: _frameWidth),
      ),
      child: SizedBox.fromSize(
        size: size,
        child: ClipRect(
          child: Stack(
            children: [
              // Sized ahead, so what is under it stays put while it loads.
              Positioned.fill(
                child: Image(image: CreditsScreen.picture, fit: BoxFit.cover),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [.55, 1],
                      colors: [Color(0x00000000), Color(0xAA140A05)],
                    ),
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _clock,
                builder: (context, _) {
                  final seconds = _clock.value * _clock.duration!.inSeconds;
                  final span = size.width + runnerWidth;
                  final x = (seconds * _runnerSpeed) % span - runnerWidth;
                  final step =
                      (seconds / PlayerAnimationSet.runTimes.first).floor() %
                          PlayerAnimationSet.runTimes.length;
                  return Positioned(
                    left: x.roundToDouble(),
                    bottom: -4,
                    child: Stack(
                      children: [
                        for (final sheet in [set.going.fighter, set.going.gun])
                          if (sheet != null)
                            SheetFrame(sheet,
                                frame: step,
                                frameSize: _runnerFrame,
                                scale: _runnerScale),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String heading, List<Widget> lines) => SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GameText(heading, isTitle: true, fontSize: _headingSize),
            const SizedBox(height: 8),
            ...lines,
          ],
        ),
      );

  Widget _links(List<(String, String)> links) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final (label, url) in links)
            _LinkChip(label, onTap: () => unawaited(_open(url))),
        ],
      );

  static Future<void> _open(String link) async {
    final url = Uri.parse(link);
    if (!await launchUrl(url)) {
      debugPrint('Could not launch $url');
    }
  }
}

/// A link in a small brass frame that lights up under the pointer.
class _LinkChip extends StatefulWidget {
  static const _fontSize = 15.0;
  static const _lit = Color(0x449C6B30);

  final String label;
  final VoidCallback onTap;

  const _LinkChip(this.label, {required this.onTap});

  @override
  State<_LinkChip> createState() => _LinkChipState();
}

class _LinkChipState extends State<_LinkChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: _hovered ? _LinkChip._lit : null,
              border: Border.all(
                color: _hovered
                    ? GameMenu.brightFrameColor
                    : GameMenu.dimFrameColor,
                width: 2,
              ),
            ),
            child: GameText(
              widget.label,
              fontSize: _LinkChip._fontSize,
              fontFamily: null,
              color: _hovered ? GameTextStyle.titleColor : null,
            ),
          ),
        ),
      );
}
