import 'package:flutter/material.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

/// The duel/survival switch with its pitch. Editable where [onToggle] is
/// given, read-only for a joining guest.
class ModeSwitch extends StatelessWidget {
  final bool survival;
  final VoidCallback? onToggle;

  const ModeSwitch({required this.survival, this.onToggle, super.key});

  @override
  Widget build(BuildContext context) {
    final toggle = onToggle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (toggle != null) TapText('< ', onTap: toggle),
            GameText(survival ? 'SURVIVAL' : 'DUEL', isTitle: true),
            if (toggle != null) TapText(' >', onTap: toggle),
          ],
        ),
        const SizedBox(height: 8),
        GameText(
          survival
              ? 'Bandits come in waves,\nharder every time.'
              : 'Last team standing wins.',
          fontSize: 14,
          align: TextAlign.center,
        ),
      ],
    );
  }
}
