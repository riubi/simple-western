import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/interface/game_text_style.dart';

/// The wave and the bandits down in survival, on a small framed board at
/// the top middle of the screen. It hides under the pause menu, but stays
/// up on the game-over screen to tell how far the players got.
class WaveScore extends TextComponent with HasGameReference<GameApp> {
  static const _top = 14.0;
  static const _gap = '    ';

  /// Room around the words on the board, and its colours: dark wood in the
  /// menus' brass.
  static const _paddingX = 12.0;
  static const _paddingY = 6.0;
  static const _frameWidth = 2.0;
  static const _board = Color(0xD91A0F08);
  static const _frame = Color(0xFF9C6B30);

  final Paint _boardPaint = Paint()..color = _board;
  final Paint _framePaint = Paint()
    ..color = _frame
    ..style = PaintingStyle.stroke
    ..strokeWidth = _frameWidth
    ..isAntiAlias = false;

  WaveScore()
      : super(
          anchor: Anchor.topCenter,
          textRenderer: TextPaint(
            style:
                GameTextStyle.build(fontSize: 14, letterSpacing: 3, height: 1),
          ),
        );

  void show({required int wave, required int kills}) =>
      text = 'WAVE $wave${_gap}DOWN $kills';

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    position = Vector2(size.x / 2, _top + _paddingY);
  }

  @override
  void render(Canvas canvas) {
    if (game.isPauseMenuOpen) {
      return;
    }

    final board = Rect.fromLTWH(
        -_paddingX, -_paddingY, size.x + _paddingX * 2, size.y + _paddingY * 2);
    canvas
      ..drawRect(board, _boardPaint)
      ..drawRect(board.deflate(_frameWidth / 2), _framePaint);
    super.render(canvas);
  }
}
