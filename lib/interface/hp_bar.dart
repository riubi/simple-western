import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/entity/player.dart';

/// The player's health in its team's colour: a notch for every hit point,
/// lit along its top, the lost ones dark. It flashes white at a hit. A
/// fighter much tougher than a person, such as a gang's boss, has a longer
/// bar, so its notches stay apart.
class HpBar extends PositionComponent {
  static const double barWidth = 28;
  static const double barHeight = 3;

  /// The narrowest a notch gets before the bar grows longer.
  static const _narrowestNotch = 2.0;
  static const double borderWidth = 1;
  static const _gap = 1.0;
  static const _flashTime = .12;

  static const _outline = Color(0xFF000000);
  static const _lost = Color(0xFF3A2A20);
  static const _flash = Color(0xFFFFFFFF);

  final Player player;

  final Paint _paint = Paint()..isAntiAlias = false;
  late final Color _lit = Color.lerp(player.team.color, _flash, .4)!;
  int _hp = 0;
  double _flashLeft = 0;

  HpBar(this.player)
      : super(
            size: Vector2(widthFor(player.maxHp) + borderWidth * 2,
                barHeight + borderWidth * 2));

  /// How long the bar is, inside its border, for [maxHp] notches.
  static double widthFor(int maxHp) =>
      max(barWidth, maxHp * (_narrowestNotch + _gap) - _gap);

  @override
  Future<void> onLoad() async {
    _hp = player.hp;
    player
      ..addDamageListener(_show)
      ..addHealListener(_show);
    await super.onLoad();
  }

  @override
  void onRemove() {
    player
      ..removeDamageListener(_show)
      ..removeHealListener(_show);
    super.onRemove();
  }

  @override
  void update(double dt) {
    if (_flashLeft > 0) {
      _flashLeft -= dt;
    }
    super.update(dt);
  }

  @override
  void render(Canvas canvas) {
    _paint.color = _outline;
    canvas.drawRect(size.toRect(), _paint);

    final notches = player.maxHp;
    final notch = (size.x - borderWidth * 2 - _gap * (notches - 1)) / notches;
    final flashing = _flashLeft > 0;
    for (var i = 0; i < notches; i++) {
      final left = borderWidth + i * (notch + _gap);
      final rect = Rect.fromLTWH(left, borderWidth, notch, barHeight);
      final full = i < _hp;
      _paint.color = flashing && full
          ? _flash
          : full
              ? player.team.color
              : _lost;
      canvas.drawRect(rect, _paint);
      if (full && !flashing) {
        _paint.color = _lit;
        canvas.drawRect(
            Rect.fromLTWH(left, borderWidth, notch, borderWidth), _paint);
      }
    }
  }

  void _show(int hp) {
    if (hp < _hp) {
      _flashLeft = _flashTime;
    }
    _hp = hp;
  }
}
