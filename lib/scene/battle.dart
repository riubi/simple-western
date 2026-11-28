import 'dart:math';
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:simple_western/behavioral/borderable.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/entity/player.dart';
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

  /// Scenery outside the walls on each side, and how far from them it goes.
  static const _sceneryPerSide = 5;
  static const _sceneryNear = 60.0;
  static const _sceneryFar = 160.0;
  static const _sceneryTop = 30.0;
  static const _sceneryBottom = 290.0;

  /// Darkens the ground outside the walls, so players see where they end.
  static final _outsidePaint = Paint()..color = const Color(0x29000000);
  static const _outsideReach = 4000.0;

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
      RectangleHitbox(),
      ...cover,
      ..._plantsAround(cover),
      ..._sceneryOutside(_Side.left),
      ..._sceneryOutside(_Side.right),
      ..._leftTeam,
      ..._rightTeam,
    ]);

    await super.onLoad();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    canvas
      ..drawRect(
          Rect.fromLTRB(-_outsideReach, 0, 0, _outsideReach), _outsidePaint)
      ..drawRect(
          Rect.fromLTRB(size.x, 0, size.x + _outsideReach, _outsideReach),
          _outsidePaint)
      ..drawRect(
          Rect.fromLTRB(0, size.y, size.x, _outsideReach), _outsidePaint);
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

  /// Low plants scattered over the arena, clear of the cover. Players and
  /// bullets pass through them, so where they grow doesn't matter for play.
  Iterable<Scenery> _plantsAround(List<CommonObject> cover) sync* {
    final taken = [
      for (final piece in cover) _footprint(piece.position, piece.asset)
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
      yield Scenery(position, kind);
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
