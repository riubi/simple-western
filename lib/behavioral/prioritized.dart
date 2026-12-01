import 'package:flame/components.dart';

mixin Prioritized on PositionComponent {
  static const topPriority = 10000;

  /// Over everyone in the arena, who sort by their feet from [topPriority]
  /// up: for what flies or flares up above them.
  static const overArena = topPriority + 1000;

  /// In front of whatever stands further up the ground than [y].
  static int atGround(double y) => topPriority + y.toInt();

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    updatePriority();
  }

  @override
  void update(double dt) {
    updatePriority();

    super.update(dt);
  }

  void updatePriority() {
    priority = topPriority + position.y.toInt() + size.y.toInt();
  }
}
