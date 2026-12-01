import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/effect/blast.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/breakable_object.dart';

/// Cover full of powder, such as a barrel. Bullets wear it down as they do
/// other cover, but it breaks with a [Blast].
class ExplosiveObject extends BreakableObject with HasGameReference<GameApp> {
  ExplosiveObject(super.position, super.asset);

  @override
  Future<void> onLoad() async {
    await Flame.images.load(Blast.scorchAsset);
    await super.onLoad();
  }

  /// Blows the prop up at once, as a blast next to it does.
  void detonate() {
    if (!eliminated && isMounted) {
      damage(hp);
    }
  }

  @override
  void onEliminating() {
    final ground = footprint;
    Blast.setOff(
      parent!,
      centre: ground.center,
      ground: ground.bottom,
      game: game,
      source: this,
    );
    super.onEliminating();
  }
}
