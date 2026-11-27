import 'package:flutter/material.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/skip_on_input.dart';

class GuideScreen extends StatelessWidget {
  static const double _spacing = 160;

  final VoidCallback onDismiss;
  final bool isTouchDevice;

  const GuideScreen({
    required this.onDismiss,
    required this.isTouchDevice,
    super.key,
  });

  @override
  Widget build(BuildContext context) => SkipOnInput(
        onSkip: onDismiss,
        child: GameMenu(
          title: 'Control Guide',
          content: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: _spacing,
              children: isTouchDevice
                  ? [
                      _playerGuide('Player 1',
                          'Left stick - Move\nFIRE - Shoot\nRELOAD - Reload\nII - Pause'),
                    ]
                  : [
                      _playerGuide('Player 1',
                          'W,A,S,D - Move\nSpace - Shoot\nR - Reload'),
                      _playerGuide('Player 2',
                          'Arrows - Move\nShift - Shoot\nEnter - Reload'),
                    ],
            ),
            const SizedBox(height: _spacing / 2),
            ContinuePrompt(isTouchDevice: isTouchDevice),
          ],
        ),
      );

  Widget _playerGuide(String player, String controls) => Column(
        children: [
          GameText(player, isTitle: true, fontSize: 32),
          const SizedBox(height: 20),
          GameText(controls, fontSize: 26),
        ],
      );
}
