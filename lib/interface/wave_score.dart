import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/interface/game_text_style.dart';

/// The wave and the bandits down in survival, at the top middle of the
/// screen. It hides under the pause menu, but stays up on the game-over
/// screen to tell how far the players got.
class WaveScore extends TextComponent with HasGameReference<GameApp> {
  static const _top = 14.0;
  static const _gap = '    ';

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
    position = Vector2(size.x / 2, _top);
  }

  @override
  void render(Canvas canvas) {
    if (!game.isPauseMenuOpen) {
      super.render(canvas);
    }
  }
}
