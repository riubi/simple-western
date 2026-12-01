import 'package:flutter/material.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/skip_on_input.dart';

/// The controls, each as the keys to press beside what they do: for both
/// players on a keyboard, or the on-screen controls on a touch screen.
class GuideScreen extends StatelessWidget {
  static const _columnGap = 72.0;
  static const _rowGap = 10.0;
  static const _actionGap = 14.0;
  static const _headingSize = 24.0;
  static const _actionSize = 18.0;

  static const _keyboard = [
    (
      'PLAYER 1',
      [
        (['W', 'A', 'S', 'D'], 'MOVE'),
        (['SPACE'], 'SHOOT'),
        (['R'], 'RELOAD'),
        (['E'], 'DYNAMITE'),
      ],
    ),
    (
      'PLAYER 2',
      [
        (['ARROWS'], 'MOVE'),
        (['R SHIFT'], 'SHOOT'),
        (['ENTER'], 'RELOAD'),
        (['/'], 'DYNAMITE'),
      ],
    ),
  ];

  static const _touch = [
    (
      'PLAYER 1',
      [
        (['STICK'], 'MOVE'),
        (['FIRE'], 'SHOOT'),
        (['RELOAD'], 'RELOAD'),
        (['TNT'], 'DYNAMITE'),
        (['II'], 'PAUSE'),
      ],
    ),
  ];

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
          title: 'CONTROLS',
          content: [
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: _columnGap,
              children: [
                for (final (player, controls)
                    in isTouchDevice ? _touch : _keyboard)
                  _playerGuide(player, controls),
              ],
            ),
            if (!isTouchDevice) ...[
              const SizedBox(height: _rowGap * 2),
              _control(const ['ESC'], 'PAUSE'),
            ],
            const SizedBox(height: 36),
            ContinuePrompt(isTouchDevice: isTouchDevice),
          ],
        ),
      );

  Widget _playerGuide(String player, List<(List<String>, String)> controls) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GameText(player, isTitle: true, fontSize: _headingSize),
          const SizedBox(height: _rowGap),
          for (final (keys, action) in controls)
            Padding(
              padding: const EdgeInsets.only(top: _rowGap),
              child: _control(keys, action),
            ),
        ],
      );

  Widget _control(List<String> keys, String action) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final key in keys) _KeyCap(key),
          const SizedBox(width: _actionGap),
          GameText(action, fontSize: _actionSize),
        ],
      );
}

/// A key on a keyboard, or a control on the screen, as a small raised cap.
class _KeyCap extends StatelessWidget {
  static const _fontSize = 14.0;
  static const _face = Color(0x339C6B30);
  static const _side = Color(0xFF5A3A16);

  final String label;

  const _KeyCap(this.label);

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(right: 4),
        constraints: const BoxConstraints(minWidth: 30),
        padding: const EdgeInsets.fromLTRB(7, 2, 7, 1),
        decoration: const BoxDecoration(
          color: _face,
          border: Border(
            top: BorderSide(color: GameMenu.brightFrameColor, width: 2),
            left: BorderSide(color: GameMenu.frameColor, width: 2),
            right: BorderSide(color: GameMenu.frameColor, width: 2),
            bottom: BorderSide(color: _side, width: 4),
          ),
        ),
        child: GameText(label, fontSize: _fontSize, align: TextAlign.center),
      );
}
