import 'package:flutter/painting.dart';

/// Text style shared by the menus and the in-game labels.
class GameTextStyle {
  static const fontFamily = 'RaleWay';
  static const titleColor = Color.fromRGBO(218, 77, 54, 0.9);
  static const _textColor = Color(0xFFFFFFFF);
  static const _shadows = [
    Shadow(offset: Offset(1, 1), blurRadius: 2, color: Color(0xFF000000)),
  ];

  static TextStyle build({
    bool isTitle = false,
    double? fontSize,
    double? height = 1.6,
    double? letterSpacing = 5,
    String? fontFamily = GameTextStyle.fontFamily,
    Color? color,
  }) {
    color ??= isTitle ? titleColor : _textColor;

    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: height,
      // The line's extra height goes evenly above and below, so a label
      // sits in the middle of its button rather than low in it.
      leadingDistribution: TextLeadingDistribution.even,
      letterSpacing: letterSpacing,
      color: color,
      // Overlays have no Material ancestor, so turn off the debug underline.
      decoration: TextDecoration.none,
      decorationColor: color,
      shadows: _shadows,
    );
  }
}
