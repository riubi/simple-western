import 'package:flame/collisions.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/object/scenery.dart';

/// Cover: a prop that stops players and bullets.
class CommonObject extends Scenery with Obstaclable {
  CommonObject(super.position, super.asset);

  @override
  Future<void> onLoad() async {
    // Sizes the prop first, so the hitbox can fill it.
    await super.onLoad();
    await add(RectangleHitbox(isSolid: true));
  }
}
