import 'package:flame/components.dart';
import 'package:flame/palette.dart';
import 'package:simple_western/entity/gun.dart';

class ClipBar extends PositionComponent {
  static const double bulletWidth = 4;
  static const double bulletHeight = 3;
  static const double bulletSpacing = 2;
  static const double _spentOpacity = 0.2;

  final Gun gun;
  final List<RectangleComponent> _bullets = [];

  ClipBar(this.gun);

  @override
  Future<void> onLoad() async {
    for (var i = 0; i < gun.clipSize; i++) {
      _bullets.add(RectangleComponent(
        size: Vector2(bulletWidth, bulletHeight),
        paint: PaletteEntry(gun.weapon.roundColor).paint(),
        anchor: Anchor.topCenter,
        position: Vector2(i * (bulletWidth + bulletSpacing), 0),
      ));
    }

    gun.addClipListener(_onClipUpdate);
    _onClipUpdate(gun.bullets);

    await addAll(_bullets);
    await super.onLoad();
  }

  @override
  void onRemove() {
    gun.removeClipListener(_onClipUpdate);
    super.onRemove();
  }

  void _onClipUpdate(int bullets) {
    for (var i = 0; i < _bullets.length; i++) {
      _bullets[i].opacity = i < bullets ? 1.0 : _spentOpacity;
    }
  }
}
