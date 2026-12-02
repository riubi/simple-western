import 'package:flame/components.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/ironclad.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/entity/player.dart';

/// Rolling stock on an arena's rails, a train's car: solid iron cover
/// standing on the ground it takes, which bullets only strike sparks off.
/// What drives it moves it.
///
/// Its image is drawn from [asset] at half size, standing on the bottom of
/// the ground it takes. Stock that runs either way has two rows in it:
/// facing right on top, facing left under it.
class RailCar extends PositionComponent
    with Obstaclable, Prioritized, Shadowable, Ironclad {
  final String asset;
  final int _rows;

  late final List<Sprite> _facings;
  SpriteComponent? _sprite;

  RailCar(this.asset, Vector2 size, {int rows = 1, super.position})
      : _rows = rows,
        super(size: size);

  /// Turns the car to face left, or right, as it runs that way.
  set facesLeft(bool value) {
    final sprite = _sprite;
    if (sprite != null && _rows > 1) {
      sprite.sprite = _facings[value ? 1 : 0];
    }
  }

  @override
  ShadowCaster? get shadowCaster {
    final sprite = _sprite;
    return sprite == null
        ? null
        : (
            sprite: sprite.sprite!,
            over: null,
            position: sprite.position,
            size: sprite.size
          );
  }

  @override
  Future<void> onLoad() async {
    final image = (await Sprite.load(asset)).image;
    final frame = Vector2(image.width.toDouble(), image.height / _rows);
    _facings = [
      for (var row = 0; row < _rows; row++)
        Sprite(image, srcPosition: Vector2(0, frame.y * row), srcSize: frame),
    ];
    final drawn = frame / 2;
    Shadowable.prepare(image, frame, drawn);
    await add(_sprite = SpriteComponent(
      sprite: _facings.first,
      size: drawn,
      // Whole units keep the pixels even; the bottom row is the shadow on
      // the ground.
      position: Vector2(
        (size.x / 2 - drawn.x / 2).roundToDouble(),
        (size.y - drawn.y + 1).roundToDouble(),
      ),
    ));

    await super.onLoad();
  }

  /// Of [players], those still standing on the ground the car takes, as
  /// when it rolled into them: to be run down.
  Iterable<Player> runDown(List<Player> players) {
    final ground = footprint;
    return players.where(
        (player) => !player.eliminated && player.footprint.overlaps(ground));
  }
}
