import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/interface/game_text_style.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/menu_backdrop.dart';

/// A menu screen: an optional title and header, any content and a column,
/// or a row, of buttons, on a dimmed backdrop and on a board framed in
/// brass with rivets at its corners. It scales down when the screen is too
/// small for it. The buttons answer to the arrow keys and Enter as well as
/// to taps and clicks.
class GameMenu extends StatelessWidget {
  static const _dim = Color(0xB3000000);

  /// Over the lobby's own scenery the screen is dimmed less, so it shows.
  static const _sceneryDim = Color(0x4D000000);
  static const _boardPadding = 28.0;
  static const _titleGap = 6.0;

  /// The board's frame, a bright one for what is picked on it, and a dim
  /// one for the rest of what sits on it, such as the other buttons.
  static const frameColor = Color(0xFF9C6B30);
  static const brightFrameColor = Color(0xFFD9A55B);
  static const dimFrameColor = Color(0x669C6B30);

  /// The dark line around the frame.
  static const outlineColor = Color(0xFF1A0E06);

  /// The narrowest the board gets: slim menus keep the look of wide ones.
  static const minWidth = 520.0;

  /// The menu click's loudness, as a share of the empty-clip's own.
  static const clickVolume = .5;

  final String? title;

  /// In place of the title's own colour, as for a team that won.
  final Color? titleColor;
  final Widget? header;
  final List<Widget> content;
  final Map<String, VoidCallback> buttons;

  /// A row of buttons leaves a tall menu more of a short screen.
  final Axis buttonAxis;
  final Alignment alignment;

  /// Without it the menu is silent.
  final GameAudio? audio;

  const GameMenu({
    this.title,
    this.titleColor,
    this.header,
    this.content = const [],
    this.buttons = const {},
    this.buttonAxis = Axis.vertical,
    this.alignment = Alignment.center,
    this.audio,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
              child: ColoredBox(
                  color: MenuBackdrop.isBehind(context) ? _sceneryDim : _dim)),
          Align(
            alignment: alignment,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: _Board(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: minWidth),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (title != null) ...[
                          GameText(title!, isTitle: true, color: titleColor),
                          const SizedBox(height: _titleGap),
                          const Ornament(),
                          const SizedBox(height: _titleGap * 2),
                        ],
                        if (header != null) header!,
                        ...content,
                        if (buttons.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: _Buttons(
                                buttons: buttons,
                                axis: buttonAxis,
                                audio: audio),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}

/// A rule of brass with a diamond in the middle, as under a menu's title or
/// between the parts of a page.
class Ornament extends StatelessWidget {
  static const _lineLength = 56.0;
  static const _lineHeight = 2.0;
  static const _diamond = 7.0;
  static const _gap = 6.0;

  const Ornament({super.key});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _line(fadesLeft: true),
          const SizedBox(width: _gap),
          Transform.rotate(
            angle: pi / 4,
            child: Container(
              width: _diamond,
              height: _diamond,
              color: GameMenu.brightFrameColor,
            ),
          ),
          const SizedBox(width: _gap),
          _line(fadesLeft: false),
        ],
      );

  Widget _line({required bool fadesLeft}) => Container(
        width: _lineLength,
        height: _lineHeight,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: fadesLeft
                ? const [Color(0x009C6B30), GameMenu.frameColor]
                : const [GameMenu.frameColor, Color(0x009C6B30)],
          ),
        ),
      );
}

/// The board a menu sits on: dark wood in a brass frame, outlined, lit
/// along its inner edge, riveted at the corners and casting a hard shadow.
class _Board extends StatelessWidget {
  static const _top = Color(0xF2301C10);
  static const _bottom = Color(0xF2140A05);
  static const _sheen = Color(0x40F0C080);
  static const _shadow = Color(0x99000000);
  static const _shadowOffset = Offset(6, 6);
  static const _frameWidth = 3.0;
  static const _rivet = 6.0;

  final Widget child;

  const _Board({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(
          color: GameMenu.outlineColor,
          boxShadow: [BoxShadow(color: _shadow, offset: _shadowOffset)],
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_top, _bottom],
            ),
            border: Border.all(color: GameMenu.frameColor, width: _frameWidth),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                        border: Border.all(color: _sheen, width: 1)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(GameMenu._boardPadding),
                child: child,
              ),
              for (final corner in const [
                Alignment.topLeft,
                Alignment.topRight,
                Alignment.bottomLeft,
                Alignment.bottomRight,
              ])
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Align(alignment: corner, child: const _Rivet()),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _Rivet extends StatelessWidget {
  const _Rivet();

  @override
  Widget build(BuildContext context) => Container(
        width: _Board._rivet,
        height: _Board._rivet,
        decoration: BoxDecoration(
          color: GameMenu.brightFrameColor,
          border: Border.all(color: GameMenu.outlineColor, width: 1),
        ),
      );
}

/// One button is always picked: the arrow keys move the pick and Enter
/// fires it; the pointer picks and fires too. All buttons are the same
/// width — the widest label's — and the picked one is lit, wears a bright
/// frame and has pointers at its sides.
class _Buttons extends StatefulWidget {
  static const _gap = 6.0;
  static const _paddingH = 14.0;
  static const _paddingV = 6.0;
  static const _frameWidth = 2.0;
  static const _pointerGap = 10.0;
  static const _changeTime = Duration(milliseconds: 90);

  /// A row's labels are smaller, so it fits under what the menu shows.
  static const _rowFontSize = 28.0;
  static const _pickedTop = Color(0x66D9A55B);
  static const _pickedBottom = Color(0x229C6B30);
  static const _restingFill = Color(0x1A000000);

  final Map<String, VoidCallback> buttons;
  final Axis axis;
  final GameAudio? audio;

  const _Buttons(
      {required this.buttons, required this.axis, required this.audio});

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

    // Either pair of arrows moves the pick, whichever way the buttons run.
    if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
        event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _move(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _move(1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      _fire(widget.buttons.values.elementAt(_pickedButton));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// The buttons may have changed since the pick: it stays on one.
  int get _pickedButton => _picked.clamp(0, widget.buttons.length - 1);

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
    final picked = _pickedButton;
    final vertical = widget.axis == Axis.vertical;
    final buttons = [
      for (final (index, MapEntry(key: label, value: onTap))
          in widget.buttons.entries.indexed)
        Padding(
          padding: index == 0
              ? EdgeInsets.zero
              : vertical
                  ? const EdgeInsets.only(top: _Buttons._gap)
                  : const EdgeInsets.only(left: _Buttons._gap),
          child: _button(label, onTap, index,
              isPicked: index == picked,
              fontSize: vertical ? null : _Buttons._rowFontSize),
        ),
    ];

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKey,
      // A row's buttons share its width evenly, so each is as wide as the
      // widest label, as in a column.
      child: IntrinsicWidth(
        child: vertical
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: buttons,
              )
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final button in buttons) Expanded(child: button),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _button(String label, VoidCallback onTap, int index,
          {required bool isPicked, double? fontSize}) =>
      MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _picked = index),
        child: GestureDetector(
          onTap: () => _fire(onTap),
          child: AnimatedContainer(
            duration: _Buttons._changeTime,
            padding: const EdgeInsets.symmetric(
                horizontal: _Buttons._paddingH, vertical: _Buttons._paddingV),
            decoration: BoxDecoration(
              color: isPicked ? null : _Buttons._restingFill,
              gradient: isPicked
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_Buttons._pickedTop, _Buttons._pickedBottom],
                    )
                  : null,
              border: Border.all(
                color: isPicked
                    ? GameMenu.brightFrameColor
                    : GameMenu.dimFrameColor,
                width: _Buttons._frameWidth,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Pointer(right: true, shown: isPicked),
                const SizedBox(width: _Buttons._pointerGap),
                Expanded(
                  child: Center(
                    child:
                        GameText(label, isTitle: isPicked, fontSize: fontSize),
                  ),
                ),
                const SizedBox(width: _Buttons._pointerGap),
                _Pointer(right: false, shown: isPicked),
              ],
            ),
          ),
        ),
      );
}

/// A small pixel arrow at the side of the picked button, pointing at its
/// label. It keeps its room when hidden, so the label doesn't move.
class _Pointer extends StatelessWidget {
  static const _size = Size(8, 14);

  final bool right;
  final bool shown;

  const _Pointer({required this.right, required this.shown});

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: _size,
        child: shown
            ? CustomPaint(painter: _PointerPainter(pointsRight: right))
            : null,
      );
}

class _PointerPainter extends CustomPainter {
  final bool pointsRight;

  const _PointerPainter({required this.pointsRight});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = GameTextStyle.titleColor
      ..isAntiAlias = false;
    // Columns of whole pixels, each nearer the tip a step shorter at both
    // ends.
    const column = 2.0;
    for (var x = 0.0; x < size.width; x += column) {
      final inset = pointsRight ? x : size.width - column - x;
      canvas.drawRect(
          Rect.fromLTRB(x, inset, x + column, size.height - inset), paint);
    }
  }

  @override
  bool shouldRepaint(_PointerPainter oldDelegate) =>
      oldDelegate.pointsRight != pointsRight;
}
