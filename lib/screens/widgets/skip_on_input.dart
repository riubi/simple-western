import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

/// Calls [onSkip] on any key press or on a tap anywhere over [child].
class SkipOnInput extends StatefulWidget {
  final VoidCallback onSkip;
  final Widget child;

  const SkipOnInput({required this.onSkip, required this.child, super.key});

  @override
  State<SkipOnInput> createState() => _SkipOnInputState();
}

class _SkipOnInputState extends State<SkipOnInput> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'SkipOnInput');

  @override
  void initState() {
    super.initState();
    // The game widget holds the focus, so take it explicitly to hear keys.
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: _focusNode,
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent) {
            return KeyEventResult.ignored;
          }
          widget.onSkip();
          return KeyEventResult.handled;
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onSkip,
          child: widget.child,
        ),
      );
}

/// The "press any key" hint, worded for the input the device has.
class ContinuePrompt extends StatelessWidget {
  final bool isTouchDevice;

  const ContinuePrompt({required this.isTouchDevice, super.key});

  @override
  Widget build(BuildContext context) => GameText(
        isTouchDevice ? '<Tap to continue>' : '<Press any key to continue>',
        isTitle: true,
        fontSize: 32,
      );
}
