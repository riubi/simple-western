import 'package:flutter/material.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

/// A menu screen: an optional title and header, any content and a column of
/// buttons, at the top of the screen. It scales down when the screen is too
/// small for it.
class GameMenu extends StatelessWidget {
  final String? title;
  final Widget? header;
  final List<Widget> content;
  final Map<String, VoidCallback> buttons;
  final Alignment alignment;

  const GameMenu({
    this.title,
    this.header,
    this.content = const [],
    this.buttons = const {},
    this.alignment = Alignment.topCenter,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Align(
        alignment: alignment,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) GameText(title!, isTitle: true),
                if (header != null) header!,
                ...content,
                if (buttons.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final MapEntry(key: label, value: onTap)
                            in buttons.entries)
                          TapText(label, onTap: onTap),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}
