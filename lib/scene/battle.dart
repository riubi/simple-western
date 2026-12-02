import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/borderable.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/railway.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/interface/outside_shade.dart';
import 'package:simple_western/interface/player_bars.dart';
import 'package:simple_western/object/breakable_object.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/object/crow.dart';
import 'package:simple_western/object/explosive_object.dart';
import 'package:simple_western/object/ground_decal.dart';
import 'package:simple_western/object/horse.dart';
import 'package:simple_western/object/iron_object.dart';
import 'package:simple_western/object/lantern.dart';
import 'package:simple_western/object/mirror.dart';
import 'package:simple_western/object/railroad.dart';
import 'package:simple_western/object/rails.dart';
import 'package:simple_western/object/saloon_table.dart';
import 'package:simple_western/object/scenery.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/scene/battle_map.dart';
import 'package:simple_western/scene/darkness.dart';
import 'package:simple_western/scene/sky.dart';
import 'package:simple_western/scene/wind.dart';

/// The arena: its borders, the cover, the plants, the crows, the wind, the
/// rails and what runs on them, and the players.
class Battle extends PositionComponent with Borderable {
  static const _firstRow = 80.0;
  static const _rowStep = 40.0;

  /// Share of the width between a team and its wall.
  static const _teamColumn = .3;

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

  /// Room kept between restored cover and anyone standing by its spot.
  static const _restoreRoom = 2.0;

  /// How many flocks of crows sit about the arena at the start, how many
  /// crows a flock has at most and how close together they sit. They keep
  /// far enough from the fighters not to fly off at once.
  static const _flocks = 2;
  static const _flockSize = 3;
  static const _flockSpread = 14.0;
  static const _crowRoom = 70.0;

  /// How many crows land between survival waves, at most.
  static const _landingCrows = 3;

  /// How long a fallen bandit lies before it blinks out, and how.
  static const _fallenLieTime = 2.0;
  static const _blinkTime = .12;
  static const _blinks = 8;

  final Set<Player> _leftTeam;
  final Set<Player> _rightTeam;
  final BattleMap _map;

  /// Given by the match in an online duel, so both ends build the same
  /// plants, decals and scenery.
  final Random _random;

  /// Each piece of the map's cover, where it stands and what stands there
  /// now: null once bullets broke it.
  final List<(CommonObjectAsset, Vector2, CommonObject?)> _cover = [];

  /// The props inside the arena, which turn see-through over a player
  /// behind them.
  final List<Scenery> _props = [];

  Battle(this._leftTeam, this._rightTeam, this._map, Vector2 size,
      Vector2 position,
      {Random? random})
      : _random = random ?? Random(),
        super(size: size, position: position, anchor: Anchor.topCenter);

  BattleMap get map => _map;

  /// The ground the setting's rails take, if it has any.
  late final Rect? _rails = _map.setting.railway?.bandIn(size);

  /// Where the player in [row] of [team] stands at the start, in an arena
  /// [width] wide.
  static Rect startOf(double width, {required Team team, required int row}) {
    final playerSize = Player.standingSize;
    final wallGap = width * _teamColumn;
    return Rect.fromLTWH(
      team == Team.left ? wallGap : width - wallGap - playerSize.x,
      _firstRow + row * _rowStep,
      playerSize.x,
      playerSize.y,
    );
  }

  /// Everywhere a player may start in an arena [width] wide, in any row of
  /// either team.
  static List<Rect> everyStart(double width) => [
        for (final team in Team.values)
          for (var row = 0; row < MatchSetup.maxPerTeam; row++)
            startOf(width, team: team, row: row),
      ];

  @override
  Future<void> onLoad() async {
    _placeTeam(_leftTeam, Team.left);
    _placeTeam(_rightTeam, Team.right);

    for (final (kind, position) in _map.cover) {
      _cover.add((kind, position.clone(), _solid(position.clone(), kind)));
    }
    final cover = [for (final (_, _, piece) in _cover) piece!];
    final plants = _plantsAround(cover).toList();
    final lamps = [
      for (final spot in _map.lamps) Lantern(spot.clone(), _map.setting.lamp),
    ];
    _props.addAll([...cover, ...plants, ...lamps]);

    final indoors = _map.setting.indoors;
    await addAll([
      ..._railway(),
      if (!indoors) ..._decalsAround(cover),
      ...cover,
      ...plants,
      ...lamps,
      ..._sceneryOutside(Team.left),
      ..._sceneryOutside(Team.right),
      if (!indoors) ...[
        ..._crowsAround(cover),
        Wind(size),
      ],
      ..._leftTeam,
      ..._rightTeam,
      OutsideShade(size, priority: _shadePriority),
      if (_map.night)
        indoors
            ? Darkness(stars: false)
            : Darkness(moon: Offset(size.x / 2 + Sky.moonAt.x, Sky.moonAt.y)),
    ]);

    await super.onLoad();
  }

  /// Both teams' fighters.
  Iterable<Player> get _everyone => _leftTeam.followedBy(_rightTeam);

  /// The setting's rails, if it has any, and what runs on them, coming and
  /// going as the map's timetable says.
  Iterable<Component> _railway() sync* {
    final rails = _rails;
    if (rails == null) {
      return;
    }
    switch (_map.setting.railway!) {
      case Railway.railroad:
        yield Rails(rails);
        yield Railroad(band: rails, width: size.x, seed: _map.timetable);
    }
  }

  @override
  void update(double dt) {
    final living = [
      for (final player in _everyone)
        if (!player.eliminated) player,
    ];
    _props.removeWhere((prop) => prop.isRemoved);
    for (final prop in _props) {
      prop.seeThrough = living
          .any((player) => prop.hides(player.body, player.footprint.bottom));
    }

    super.update(dt);
  }

  /// Brings [player] into the right team in the middle of a fight, at
  /// [at], which may be past a wall: from there the player can only walk
  /// in.
  void bringIn(Player player, Vector2 at) {
    if (at.x > size.x / 2) {
      player.turnLeft();
    }
    player
      ..position = at
      ..add(PlayerBars(player));
    _rightTeam.add(player);
    add(player);
  }

  /// Takes a [fallen] player of the right team away: it lies a moment,
  /// blinks and is gone, so the arena doesn't fill up with bodies.
  void clearAway(Player fallen) {
    var blinks = 0;
    fallen.add(TimerComponent(
      period: _fallenLieTime,
      removeOnFinish: true,
      onTick: () => fallen.add(TimerComponent(
        period: _blinkTime,
        repeat: true,
        onTick: () {
          fallen.isVisible = !fallen.isVisible;
          if (++blinks >= _blinks) {
            _rightTeam.remove(fallen);
            fallen.removeFromParent();
          }
        },
      )),
    ));
  }

  /// Puts back the cover bullets broke or blasts blew up, in a puff of
  /// dust, where nobody stands in the way. The wreck it left goes, soot and
  /// all.
  void restoreCover() {
    final living = [
      for (final player in _everyone)
        if (!player.eliminated) player.footprint,
    ];
    for (var i = 0; i < _cover.length; i++) {
      final (kind, position, piece) = _cover[i];
      if (piece != null && !piece.isRemoved) {
        continue;
      }
      final spot = kind.footprintAt(position);
      if (living.any(spot.inflate(_restoreRoom).overlaps)) {
        continue;
      }

      for (final wreck in children.whereType<GroundDecal>().toList()) {
        if (wreck.asset == null &&
            (wreck.position.toOffset() & wreck.size.toSize()).overlaps(spot)) {
          wreck.removeFromParent();
        }
      }
      final restored = _solid(position, kind);
      _cover[i] = (kind, position, restored);
      _props.add(restored);
      addAll([
        restored,
        PixelEffects.dust(Vector2(spot.center.dx, spot.bottom),
            // In front of the restored piece, which sorts by its bottom.
            priority: Prioritized.atGround(spot.bottom) + 1,
            count: 8,
            spread: spot.width / 2),
      ]);
    }
  }

  /// Brings a few crows flying in to land where nobody stands, as after a
  /// survival wave, when the street goes quiet. Only for the eye, so each
  /// screen picks its own.
  void landCrows() {
    if (_map.setting.indoors) {
      return;
    }
    final random = Random();
    final count = 1 + random.nextInt(_landingCrows);
    final taken = _crowRoomAround([
      for (final child in children)
        if (child is CommonObject) child.footprint,
    ]);
    for (final spot in _freeSpots(count, taken, random)) {
      add(Crow.landing(spot, fromLeft: random.nextBool(), random: random));
    }
  }

  /// Brings back the horses that ran off, as the street goes quiet between
  /// survival waves.
  void bringHorsesBack() {
    for (final horse in children.whereType<Horse>()) {
      horse.comeBack();
    }
  }

  void _placeTeam(Set<Player> players, Team team) {
    var row = 0;
    for (final player in players) {
      final start = startOf(size.x, team: team, row: row++);
      if (team == Team.right) {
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
        piece.asset.footprintAt(piece.position).inflate(_plantMargin),
      for (final player in _everyone)
        (player.position.toOffset() & player.size.toSize()).inflate(teamMargin),
      if (_rails case final rails?) rails.inflate(_plantMargin),
      for (final lamp in _lampGrounds) lamp.inflate(_plantMargin),
    ];
    var placed = 0;

    final setting = _map.setting;
    for (var attempt = 0;
        placed < setting.plantCount && attempt < 50;
        attempt++) {
      final kind = CommonObjectAsset.randomOf(setting.plants, _random);
      final position = Vector2(
        _random.nextDouble() * (size.x - kind.hitbox.$1),
        _random.nextDouble() * (size.y - kind.hitbox.$2),
      );
      final footprint = kind.footprintAt(position).inflate(_plantMargin);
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
        piece.asset.footprintAt(piece.position).inflate(_decalMargin),
      if (_rails case final rails?) rails.inflate(_decalMargin),
      for (final lamp in _lampGrounds) lamp.inflate(_decalMargin),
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

  /// Flocks of crows on the ground, away from the cover and the fighters.
  Iterable<Crow> _crowsAround(List<CommonObject> cover) sync* {
    final taken = _crowRoomAround([
      for (final piece in cover) piece.asset.footprintAt(piece.position),
      ..._lampGrounds,
    ]);
    for (final spot in _freeSpots(_flocks, taken, _random)) {
      final crows = 1 + _random.nextInt(_flockSize);
      for (var i = 0; i < crows; i++) {
        yield Crow(
          Vector2(
            (spot.x + (_random.nextDouble() * 2 - 1) * _flockSpread)
                .roundToDouble(),
            (spot.y + (_random.nextDouble() * 2 - 1) * _flockSpread / 2)
                .roundToDouble(),
          ),
          facesLeft: _random.nextBool(),
        );
      }
    }
  }

  /// The ground the lamps lit about the arena at night stand on.
  Iterable<Rect> get _lampGrounds => [
        for (final spot in _map.lamps) _map.setting.lamp.footprintAt(spot),
      ];

  /// What crows keep clear of: [solids], and every living fighter by
  /// enough not to be startled.
  List<Rect> _crowRoomAround(List<Rect> solids) => [
        for (final solid in solids) solid.inflate(_flockSpread),
        for (final player in _everyone)
          if (!player.eliminated) player.footprint.inflate(_crowRoom),
        if (_rails case final rails?) rails.inflate(_flockSpread),
      ];

  /// Up to [count] spots on the ground inside the arena, clear of [taken]
  /// and of each other.
  Iterable<Vector2> _freeSpots(
      int count, List<Rect> taken, Random random) sync* {
    final margin = _flockSpread * 2;
    var found = 0;
    for (var attempt = 0; found < count && attempt < 40; attempt++) {
      final spot = Offset(
        margin + random.nextDouble() * (size.x - margin * 2),
        margin + random.nextDouble() * (size.y - margin * 2),
      );
      final room = Rect.fromCenter(
          center: spot, width: _flockSpread * 2, height: _flockSpread);
      if (taken.any(room.overlaps)) {
        continue;
      }
      taken.add(room.inflate(_flockSpread));
      found++;
      yield Vector2(spot.dx.roundToDouble(), spot.dy.roundToDouble());
    }
  }

  /// Props outside [side]'s wall, to frame the arena: where the map's
  /// setting puts them, or else of its kinds scattered at random. A horse
  /// there runs off away from the arena when frightened.
  Iterable<PositionComponent> _sceneryOutside(Team side) sync* {
    PositionComponent prop(CommonObjectAsset kind, double x, double y) =>
        switch (kind) {
          CommonObjectAsset.horse =>
            Horse(Vector2(x, y), runsLeft: side == Team.left),
          // At night the lamps are lit.
          CommonObjectAsset.lamp ||
          CommonObjectAsset.lantern when _map.night =>
            Lantern(Vector2(x, y), kind),
          CommonObjectAsset.table => SaloonTable(Vector2(x, y)),
          CommonObjectAsset.mirror => Mirror(Vector2(x, y)),
          CommonObjectAsset.cabinet => Cabinet(Vector2(x, y)),
          _ => Scenery(Vector2(x, y), kind),
        };

    for (final (kind, out, y) in _map.setting.frame) {
      yield prop(
          kind, side == Team.left ? -out - kind.hitbox.$1 : size.x + out, y);
    }
    if (_map.setting.frame.isNotEmpty) {
      return;
    }

    for (var i = 0; i < _sceneryPerSide; i++) {
      final kind = CommonObjectAsset.randomOf(_map.setting.outside, _random);
      final distance =
          _sceneryNear + _random.nextDouble() * (_sceneryFar - _sceneryNear);
      final x =
          side == Team.left ? -distance - kind.hitbox.$1 : size.x + distance;
      final y =
          _sceneryTop + _random.nextDouble() * (_sceneryBottom - _sceneryTop);

      yield prop(kind, x, y.roundToDouble());
    }
  }

  /// A prop players can't walk through, which bullets break when it is of
  /// a breakable kind, and blow up when it is full of powder. A saloon's
  /// table has bottles on it, and bullets strike sparks off iron.
  static CommonObject _solid(Vector2 position, CommonObjectAsset kind) =>
      switch (kind) {
        CommonObjectAsset.table => SaloonTable(position),
        _ when kind.explodes => ExplosiveObject(position, kind),
        _ when kind.isBreakable => BreakableObject(position, kind),
        _ when kind.isIron => IronObject(position, kind),
        _ => CommonObject(position, kind),
      };
}
