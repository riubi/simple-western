import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

/// A menu screen: an optional title and header, any content and a column of
/// buttons, on a dimmed backdrop and in a framed board. It scales down when
/// the screen is too small for it. The buttons answer to the arrow keys and
/// Enter as well as to taps and clicks.
class GameMenu extends StatelessWidget {
  static const _dim = Color(0xB3000000);
  static const _board = Color(0xD91A0F08);
  static const _frame = Color(0xFF9C6B30);
  static const _frameWidth = 4.0;
  static const _boardPadding = 28.0;

  /// The narrowest the board gets: slim menus keep the look of wide ones.
  static const minWidth = 520.0;

  /// The menu click's loudness, as a share of the empty-clip's own.
  static const clickVolume = .5;

  final String? title;
  final Widget? header;
  final List<Widget> content;
  final Map<String, VoidCallback> buttons;
  final Alignment alignment;

  /// Without it the menu is silent.
  final GameAudio? audio;

  const GameMenu({
    this.title,
    this.header,
    this.content = const [],
    this.buttons = const {},
    this.alignment = Alignment.topCenter,
    this.audio,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: _dim)),
          Align(
            alignment: alignment,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                margin: const EdgeInsets.all(40),
                padding: const EdgeInsets.all(_boardPadding),
                decoration: BoxDecoration(
                  color: _board,
                  border: Border.all(color: _frame, width: _frameWidth),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: minWidth),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (title != null) GameText(title!, isTitle: true),
                      if (header != null) header!,
                      ...content,
                      if (buttons.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: _Buttons(buttons: buttons, audio: audio),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}

/// One button is always picked: the arrow keys move the pick and Enter
/// fires it; the pointer picks and fires too. All buttons are the same
/// width — the widest label's — and the picked one wears a bright frame.
class _Buttons extends StatefulWidget {
  static const _gap = 8.0;
  static const _paddingH = 20.0;
  static const _paddingV = 10.0;
  static const _frameWidth = 2.0;
  static const _dimFrame = Color(0x669C6B30);
  static const _pickedShade = Color(0x339C6B30);

  final Map<String, VoidCallback> buttons;
  final GameAudio? audio;

  const _Buttons({required this.buttons, required this.audio});

  @override
  State<_Buttons> createState() => _ButtonsState();
}

class _ButtonsState extends State<_Buttons> {
  final FocusNode _focusNode = FocusNode();
  int _picked = 0;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _move(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _move(1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      _fire(widget.buttons.values.elementAt(_picked));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _move(int step) => setState(() {
        final count = widget.buttons.length;
        _picked = (_picked + step + count) % count;
      });

  void _fire(VoidCallback action) {
    widget.audio?.play(Sound.emptyClip, volume: GameMenu.clickVolume);
    action();
  }

  @override
  Widget build(BuildContext context) {
    // The buttons may have changed between builds: keep the pick on one.
    final picked = _picked.clamp(0, widget.buttons.length - 1);

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKey,
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, MapEntry(key: label, value: onTap))
                in widget.buttons.entries.indexed)
              Padding(
                padding: EdgeInsets.only(top: index == 0 ? 0 : _Buttons._gap),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => setState(() => _picked = index),
                  child: GestureDetector(
                    onTap: () => _fire(onTap),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: _Buttons._paddingH,
                          vertical: _Buttons._paddingV),
                      decoration: BoxDecoration(
                        color: index == picked ? _Buttons._pickedShade : null,
                        border: Border.all(
                          color: index == picked
                              ? GameMenu._frame
                              : _Buttons._dimFrame,
                          width: _Buttons._frameWidth,
                        ),
                      ),
                      child: Center(
                        child: GameText(label, isTitle: index == picked),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
