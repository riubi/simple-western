import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/borderable.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/outside_shade.dart';
import 'package:simple_western/interface/player_bars.dart';
import 'package:simple_western/object/breakable_object.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/object/ground_decal.dart';
import 'package:simple_western/object/scenery.dart';
import 'package:simple_western/scene/battle_map.dart';

enum _Side { left, right }

/// The arena: its borders, the cover, the plants and the players.
class Battle extends PositionComponent with Borderable {
  static const _firstRow = 80.0;
  static const _rowStep = 40.0;

  /// Share of the width between a team and its wall.
  static const _teamColumn = .3;

  static const _plantsInside = 6;

  /// Room around each plant and each piece of cover. Twice it is more than
  /// a player is tall, so a bush can't close a way between them.
  static const _plantMargin = 14.0;

  /// Room kept free of plants around where a player starts.
  static const teamMargin = 24.0;

  /// Flat details on the ground, and the room they keep from the cover.
  static const _decals = 7;
  static const _decalSize = Size(20, 14);
  static const _decalMargin = 6.0;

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

  /// The props inside the arena, which turn see-through over a player
  /// behind them.
  final List<Scenery> _props = [];

  Battle(this._leftTeam, this._rightTeam, Vector2 size, Vector2 position)
      : super(size: size, position: position, anchor: Anchor.topCenter);

  /// Where the player in [row] of the left or the right team stands at the
  /// start, in an arena [width] wide.
  static Rect startOf(double width, {required bool left, required int row}) {
    final playerSize = Player.standingSize;
    final wallGap = width * _teamColumn;
    return Rect.fromLTWH(
      left ? wallGap : width - wallGap - playerSize.x,
      _firstRow + row * _rowStep,
      playerSize.x,
      playerSize.y,
    );
  }

  @override
  Future<void> onLoad() async {
    _placeTeam(_leftTeam, _Side.left);
    _placeTeam(_rightTeam, _Side.right);

    final map = BattleMap.all[_random.nextInt(BattleMap.all.length)];
    final cover = [
      for (final (kind, position) in map.layout(size.x)) _solid(position, kind),
    ];
    final plants = _plantsAround(cover).toList();
    _props.addAll([...cover, ...plants]);

    await addAll([
      ..._decalsAround(cover),
      ...cover,
      ...plants,
      ..._sceneryOutside(_Side.left),
      ..._sceneryOutside(_Side.right),
      ..._leftTeam,
      ..._rightTeam,
      OutsideShade(size, priority: _shadePriority),
    ]);

    await super.onLoad();
  }

  @override
  void update(double dt) {
    final living = [
      for (final player in [..._leftTeam, ..._rightTeam])
        if (!player.eliminated) player,
    ];
    _props.removeWhere((prop) => prop.isRemoved);
    for (final prop in _props) {
      prop.seeThrough = living
          .any((player) => prop.hides(player.body, player.footprint.bottom));
    }

    super.update(dt);
  }

  void _placeTeam(Set<Player> team, _Side side) {
    var row = 0;
    for (final player in team) {
      final start = startOf(size.x, left: side == _Side.left, row: row++);
      if (side == _Side.right) {
        player.turnLeft();
      }

      player
        ..position = Vector2(start.left, start.top)
        ..add(PlayerBars(player));
    }
  }

  /// Low plants scattered over the arena, clear of the cover and of where
  /// the teams start. Bullets fly over them, so where they grow barely
  /// matters for play; bushes only make players walk around them.
  Iterable<Scenery> _plantsAround(List<CommonObject> cover) sync* {
    final taken = [
      for (final piece in cover)
        _footprint(piece.position, piece.asset).inflate(_plantMargin),
      for (final player in [..._leftTeam, ..._rightTeam])
        (player.position.toOffset() & player.size.toSize()).inflate(teamMargin),
    ];
    var placed = 0;

    for (var attempt = 0; placed < _plantsInside && attempt < 50; attempt++) {
      final kind =
          CommonObjectAsset.randomOf(CommonObjectAsset.plants, _random);
      final position = Vector2(
        _random.nextDouble() * (size.x - kind.hitbox.$1),
        _random.nextDouble() * (size.y - kind.hitbox.$2),
      );
      final footprint = _footprint(position, kind).inflate(_plantMargin);
      if (taken.any(footprint.overlaps)) {
        continue;
      }

      taken.add(footprint);
      placed++;
      yield kind.isSolid ? _solid(position, kind) : Scenery(position, kind);
    }
  }

  /// Stones, cracks and bones on the ground, apart from each other and from
  /// the cover.
  Iterable<GroundDecal> _decalsAround(List<CommonObject> cover) sync* {
    final taken = [
      for (final piece in cover)
        _footprint(piece.position, piece.asset).inflate(_decalMargin),
    ];
    var placed = 0;

    for (var attempt = 0; placed < _decals && attempt < 50; attempt++) {
      final spot = Offset(
            _random.nextDouble() * (size.x - _decalSize.width),
            _random.nextDouble() * (size.y - _decalSize.height),
          ) &
          _decalSize;
      if (taken.any(spot.overlaps)) {
        continue;
      }

      taken.add(spot.inflate(_decalMargin));
      placed++;
      yield GroundDecal(
        GroundDecal.assets[_random.nextInt(GroundDecal.assets.length)],
        // Whole units keep the pixels even.
        Vector2(spot.left.roundToDouble(), spot.top.roundToDouble()),
      );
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

  /// A prop players can't walk through, which bullets break when it is of
  /// a breakable kind.
  static CommonObject _solid(Vector2 position, CommonObjectAsset kind) =>
      kind.isBreakable
          ? BreakableObject(position, kind)
          : CommonObject(position, kind);

  static Rect _footprint(Vector2 position, CommonObjectAsset kind) =>
      Rect.fromLTWH(position.x, position.y, kind.hitbox.$1, kind.hitbox.$2);
}
