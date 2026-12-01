import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/entity/player.dart';

/// The sticks of dynamite a player has left, standing side by side: red,
/// each with its fuse.
class StickBar extends PositionComponent {
  static const _stickWidth = 2.0;
  static const _stickHeight = 5.0;
  static const _gap = 2.0;

  static const _paper = Color(0xFFB82E24);
  static const _lit = Color(0xFFD8553E);
  static const _fuse = Color(0xFFE6D6B0);
  static const _outline = Color(0xFF000000);

  final Player player;
  final Paint _paint = Paint()..isAntiAlias = false;

  StickBar(this.player);

  @override
  void render(Canvas canvas) {
    for (var i = 0; i < player.sticks; i++) {
      final left = i * (_stickWidth + _gap);
      final stick = Rect.fromLTWH(left, 1, _stickWidth, _stickHeight);
      _paint.color = _outline;
      canvas.drawRect(stick.inflate(.5), _paint);
      _paint.color = _paper;
      canvas.drawRect(stick, _paint);
      _paint.color = _lit;
      canvas.drawRect(Rect.fromLTWH(left, 1, 1, _stickHeight), _paint);
      _paint.color = _fuse;
      canvas.drawRect(Rect.fromLTWH(left + 1, 0, 1, 1), _paint);
    }
  }
}
