import 'package:flame/collisions.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/object/scenery.dart';

/// A prop players can't walk through. When it is cover, it stops bullets
/// too.
class CommonObject extends Scenery with Obstaclable {
  CommonObject(super.position, super.asset);

  @override
  Future<void> onLoad() async {
    // Sizes the prop first, so the hitbox can fill it.
    await super.onLoad();
    await add(RectangleHitbox(isSolid: true));
  }
}
