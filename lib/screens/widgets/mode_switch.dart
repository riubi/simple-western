import 'package:flutter/material.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

/// The mode's switch with its pitch. Editable where [onStep] is given,
/// with the step to the mode before, -1, or after, 1; read-only for a
/// joining guest.
class ModeSwitch extends StatelessWidget {
  final MatchMode mode;
  final void Function(int step)? onStep;

  const ModeSwitch({required this.mode, this.onStep, super.key});

  @override
  Widget build(BuildContext context) {
    final step = onStep;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (step != null) TapText('< ', onTap: () => step(-1)),
            GameText(mode.name.toUpperCase(), isTitle: true),
            if (step != null) TapText(' >', onTap: () => step(1)),
          ],
        ),
        const SizedBox(height: 8),
        GameText(
          switch (mode) {
            MatchMode.duel => 'Last team standing wins.',
            MatchMode.survival => 'Bandits come in waves,\nharder every time.',
            MatchMode.night =>
              'Your side against bots,\nseen only in the light.',
          },
          fontSize: 14,
          align: TextAlign.center,
        ),
      ],
    );
  }
}
