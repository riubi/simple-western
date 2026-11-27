import 'package:flutter/material.dart';
import 'package:simple_western/interface/game_text_style.dart';

class GameText extends StatelessWidget {
  final String text;
  final bool isTitle;
  final double? fontSize;
  final String? fontFamily;
  final TextAlign? align;

  const GameText(
    this.text, {
    this.isTitle = false,
    this.fontSize,
    this.fontFamily = GameTextStyle.fontFamily,
    this.align,
    super.key,
  });

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: align,
        style: GameTextStyle.build(
          isTitle: isTitle,
          fontSize: fontSize,
          fontFamily: fontFamily,
        ),
      );
}

/// Text that reacts to clicks and taps.
class TapText extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final bool isTitle;
  final double? fontSize;
  final String? fontFamily;

  const TapText(
    this.text, {
    required this.onTap,
    this.isTitle = false,
    this.fontSize,
    this.fontFamily = GameTextStyle.fontFamily,
    super.key,
  });

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: GameText(
            text,
            isTitle: isTitle,
            fontSize: fontSize,
            fontFamily: fontFamily,
          ),
        ),
      );
}
