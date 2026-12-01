import 'package:flame/components.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/clip_bar.dart';
import 'package:simple_western/interface/game_text_style.dart';
import 'package:simple_western/interface/hp_bar.dart';

/// Label, in the team's colour, health and ammo shown above a player.
class PlayerBars extends PositionComponent {
  final Player player;

  PlayerBars(this.player)
      : super(
          position: Vector2(6 - player.size.x / 2, -14),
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

    player.addEliminationListener(removeFromParent);

    await addAll([playerLabel, HpBar(player), clipBar]);

    await super.onLoad();
  }

  @override
  void onRemove() {
    player.removeEliminationListener(removeFromParent);
    super.onRemove();
  }
}
