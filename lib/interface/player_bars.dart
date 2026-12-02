import 'package:flame/components.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/clip_bar.dart';
import 'package:simple_western/interface/game_text_style.dart';
import 'package:simple_western/interface/hp_bar.dart';
import 'package:simple_western/interface/stick_bar.dart';

/// Label, in the team's colour, health, ammo and dynamite shown above a
/// player. At night they fade with it.
class PlayerBars extends PositionComponent {
  /// Room between the health bar and the sticks of dynamite after it.
  static const _stickGap = 3.0;

  final Player player;

  /// Over the player, a longer health bar as much further left as right.
  PlayerBars(this.player)
      : super(
          position: Vector2(
              6 -
                  player.size.x / 2 -
                  (HpBar.widthFor(player.maxHp) - HpBar.barWidth) / 2,
              -14),
          anchor: Anchor.topLeft,
        );

  @override
  Future<void> onLoad() async {
    final clipBar = ClipBar(player.gun)
      ..position.x += 3
      ..position.y -= 4;

    final playerLabel = TextComponent(
      text: player.label,
      priority: 100,
      textRenderer: TextPaint(
        style: GameTextStyle.build(
            fontSize: 12, letterSpacing: 0, color: player.team.color),
      ),
    )
      ..position = Vector2(-2, -12)
      ..anchor = Anchor.topRight;

    final hpBar = HpBar(player);

    player.addEliminationListener(removeFromParent);

    await addAll([
      playerLabel,
      hpBar,
      clipBar,
      if (player.carriesDynamite)
        StickBar(player)..position = Vector2(hpBar.size.x + _stickGap, -2),
    ]);

    await super.onLoad();
  }

  @override
  void onRemove() {
    player.removeEliminationListener(removeFromParent);
    super.onRemove();
  }
}
