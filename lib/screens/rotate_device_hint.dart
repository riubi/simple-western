import 'package:flutter/material.dart';
import 'package:simple_western/config/platforms.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

/// Covers [child] with a hint while a phone or tablet is held upright. The
/// arena is wide, so the game is played in landscape.
class RotateDeviceHint extends StatelessWidget {
  final Widget child;

  const RotateDeviceHint({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    final isUpright = MediaQuery.orientationOf(context) == Orientation.portrait;

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (isUpright && Platforms.isTouchDevice())
          const ColoredBox(
            color: Color(0xFF000000),
            child: Center(
              child: GameText(
                'Rotate your device\nto play',
                fontSize: 24,
                align: TextAlign.center,
              ),
            ),
          ),
      ],
    );
  }
}
