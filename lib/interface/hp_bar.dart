import 'package:flame/components.dart';
import 'package:flame/palette.dart';
import 'package:simple_western/entity/player.dart';

/// The player's health, in its team's colour.
class HpBar extends PositionComponent {
  static const double barWidth = 28;
  static const double barHeight = 3;
  static const double borderWidth = 1;

  final Player player;

  final RectangleComponent _border = RectangleComponent(
    size: Vector2(barWidth + borderWidth * 2, barHeight + borderWidth * 2),
    paint: BasicPalette.black.paint(),
    anchor: Anchor.topLeft,
  );
  late final RectangleComponent _fill = RectangleComponent(
    size: Vector2(barWidth, barHeight),
    paint: PaletteEntry(player.team.color).paint(),
    anchor: Anchor.topLeft,
    position: Vector2(borderWidth, borderWidth),
  );

  HpBar(this.player);

  @override
  Future<void> onLoad() async {
    player
      ..addDamageListener(_show)
      ..addHealListener(_show);
    _show(player.hp);

    await addAll([_border, _fill]);
    await super.onLoad();
  }

  @override
  void onRemove() {
    player
      ..removeDamageListener(_show)
      ..removeHealListener(_show);
    super.onRemove();
  }

  void _show(int hp) {
    final width = hp / player.maxHp * barWidth;
    _fill.size.x = width.clamp(0, barWidth);
  }
}
