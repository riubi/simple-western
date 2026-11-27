import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:simple_western/interface/game_text_style.dart';

class FloatingText extends PositionComponent {
  static const _fadeOutTime = 1.5;
  static const _riseSpeed = 10.0;
  static const _topPadding = 17;

  final String text;
  final TextPaint textPaint;

  FloatingText(this.text, Vector2 position)
      : textPaint = TextPaint(
          style: GameTextStyle.build(fontSize: 14, letterSpacing: 0, height: 1),
        ),
        super(position: position, anchor: Anchor.bottomCenter);

  @override
  Future<void> onLoad() async {
    position.y -= _topPadding;

    await add(TimerComponent(
      period: _fadeOutTime,
      onTick: removeFromParent,
    ));

    await super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);
    position.y -= _riseSpeed * dt;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    textPaint.render(canvas, text, Vector2.zero(), anchor: Anchor.center);
  }
}
