import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/borderable.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/outside_shade.dart';
import 'package:simple_western/interface/player_bars.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/object/scenery.dart';

enum _Side { left, right }

/// The arena: its borders, the cover, the plants and the players.
class Battle extends PositionComponent with Borderable {
  static const _rowStep = 40.0;

  /// Share of the width between a team and its wall.
  static const _teamColumn = .3;

  /// Cover on the left half. Each piece gets a twin of the same kind mirrored
  /// onto the right half, so neither side has better cover.
  static final _coverSlots = [
    Vector2(100, 50),
    Vector2(175, 215),
    Vector2(320, 110),
  ];

  /// Heights of cover on the middle line, which mirrors onto itself.
  static const _middleCoverHeights = [250.0];

  static const _plantsInside = 6;
  static const _plantMargin = 8.0;

  /// Room kept free of plants around where a player starts.
  static const _teamMargin = 24.0;

  /// Scenery outside the walls on each side, and how far from them it goes.
  static const _sceneryPerSide = 5;
  static const _sceneryNear = 60.0;
  static const _sceneryFar = 160.0;
  static const _sceneryTop = 30.0;
  static const _sceneryBottom = 290.0;

  /// Above everything in the arena, so the scenery outside darkens too.
  static const _shadePriority = 1 << 20;

  final Set<Player> _leftTeam;
  final Set<Player> _rightTeam;
  final Random _random = Random();

  Battle(this._leftTeam, this._rightTeam, Vector2 size, Vector2 position)
      : super(size: size, position: position, anchor: Anchor.topCenter);

  /// Kinds and positions of the cover in an arena [width] wide.
  static List<(CommonObjectAsset, Vector2)> coverLayout(
      double width, Random random) {
    CommonObjectAsset pick() =>
        CommonObjectAsset.randomOf(CommonObjectAsset.covers, random);

    final layout = <(CommonObjectAsset, Vector2)>[];
    for (final slot in _coverSlots) {
      final kind = pick();
      layout
        ..add((kind, slot.clone()))
        ..add((kind, Vector2(width - slot.x - kind.hitbox.$1, slot.y)));
    }
    for (final y in _middleCoverHeights) {
      final kind = pick();
      layout.add((kind, Vector2(width / 2 - kind.hitbox.$1 / 2, y)));
    }
    return layout;
  }

  @override
  Future<void> onLoad() async {
    _placeTeam(_leftTeam, _Side.left);
    _placeTeam(_rightTeam, _Side.right);

    final cover = [
      for (final (kind, position) in coverLayout(size.x, _random))
        CommonObject(position, kind),
    ];

    await addAll([
      ...cover,
      ..._plantsAround(cover),
      ..._sceneryOutside(_Side.left),
      ..._sceneryOutside(_Side.right),
      ..._leftTeam,
      ..._rightTeam,
      OutsideShade(size, priority: _shadePriority),
    ]);

    await super.onLoad();
  }

  void _placeTeam(Set<Player> team, _Side side) {
    var y = _rowStep * 2;

    for (final player in team) {
      final wallGap = size.x * _teamColumn;
      final x = side == _Side.left ? wallGap : size.x - wallGap - player.size.x;

      if (side == _Side.right) {
        player.turnLeft();
      }

      player
        ..position = Vector2(x, y)
        ..add(PlayerBars(player));
      y += _rowStep;
    }
  }

  /// Low plants scattered over the arena, clear of the cover and of where
  /// the teams start. Bullets fly over them, so where they grow barely
  /// matters for play; bushes only make players walk around them.
  Iterable<Scenery> _plantsAround(List<CommonObject> cover) sync* {
    final taken = [
      for (final piece in cover) _footprint(piece.position, piece.asset),
      for (final player in [..._leftTeam, ..._rightTeam])
        (player.position.toOffset() & player.size.toSize())
            .inflate(_teamMargin),
    ];
    var placed = 0;

    for (var attempt = 0; placed < _plantsInside && attempt < 50; attempt++) {
      final kind =
          CommonObjectAsset.randomOf(CommonObjectAsset.plants, _random);
      final position = Vector2(
        _random.nextDouble() * (size.x - kind.hitbox.$1),
        _random.nextDouble() * (size.y - kind.hitbox.$2),
      );
      final footprint = _footprint(position, kind);
      if (taken.any(footprint.overlaps)) {
        continue;
      }

      taken.add(footprint);
      placed++;
      yield kind.isSolid
          ? CommonObject(position, kind)
          : Scenery(position, kind);
    }
  }

  /// Props of every kind outside a wall, to frame the arena.
  Iterable<Scenery> _sceneryOutside(_Side side) sync* {
    for (var i = 0; i < _sceneryPerSide; i++) {
      final kind =
          CommonObjectAsset.randomOf(CommonObjectAsset.values, _random);
      final distance =
          _sceneryNear + _random.nextDouble() * (_sceneryFar - _sceneryNear);
      final x =
          side == _Side.left ? -distance - kind.hitbox.$1 : size.x + distance;
      final y =
          _sceneryTop + _random.nextDouble() * (_sceneryBottom - _sceneryTop);

      yield Scenery(Vector2(x, y), kind);
    }
  }

  static Rect _footprint(Vector2 position, CommonObjectAsset kind) =>
      Rect.fromLTWH(position.x, position.y, kind.hitbox.$1, kind.hitbox.$2)
          .inflate(_plantMargin);
}
