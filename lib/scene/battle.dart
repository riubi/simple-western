import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:simple_western/behavioral/borderable.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/player_bars.dart';
import 'package:simple_western/object/common_object.dart';

enum _Side { left, right }

/// The arena: its borders, the obstacles and the players.
class Battle extends PositionComponent with Borderable {
  static const _rowStep = 40.0;
  static const _leftColumn = .3;
  static const _rightColumn = .7;

  static final _obstaclePositions = [
    Vector2(100, 70),
    Vector2(160, 190),
    Vector2(320, 240),
    Vector2(345, 30),
    Vector2(650, 150),
    Vector2(550, 240),
  ];

  final Set<Player> _leftTeam;
  final Set<Player> _rightTeam;

  Battle(this._leftTeam, this._rightTeam, Vector2 size, Vector2 position)
      : super(size: size, position: position, anchor: Anchor.topCenter);

  @override
  Future<void> onLoad() async {
    _placeTeam(_leftTeam, _Side.left);
    _placeTeam(_rightTeam, _Side.right);

    await addAll([
      RectangleHitbox(),
      ...CommonObject.getRandoms(_obstaclePositions),
      ..._leftTeam,
      ..._rightTeam,
    ]);

    await super.onLoad();
  }

  void _placeTeam(Set<Player> team, _Side side) {
    final x = size.x * (side == _Side.left ? _leftColumn : _rightColumn);
    var y = _rowStep * 2;

    for (final player in team) {
      if (side == _Side.right) {
        player.turnLeft();
      }

      player
        ..position = Vector2(x, y)
        ..add(PlayerBars(player));
      y += _rowStep;
    }
  }
}
