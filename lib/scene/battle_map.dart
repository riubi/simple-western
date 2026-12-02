import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/between.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/config/setting.dart';
import 'package:simple_western/effect/blast.dart';
import 'package:simple_western/scene/battle.dart';

/// An arena's cover, laid out at random but fair. The pieces come in twins,
/// one on each half: of the same kind, or one just as big and as hard, as
/// far from its team and on about the same rows, but not quite where a
/// mirror would put it. A few more stand on the middle line, as near to one
/// team as to the other. The first twins bullets can't break, so each team
/// always has cover that lasts. None stands on or by the setting's rails.
class BattleMap {
  /// How many twins and how many pieces on the middle line a map has, at
  /// least and at most, and how many twins at least are of the hard kind.
  /// Twins that find no room are left out.
  static const _twins = (least: 4, most: 6);
  static const _middle = (least: 1, most: 3);
  static const _hardTwins = (least: 1, most: 3);

  /// How far a twin may stand from where a mirror would put it: along the
  /// arena freely, but across it hardly, as the rows a piece covers matter.
  static const _twinShift = (x: 45.0, y: 14.0);

  /// How much bigger a twin may be, so it covers about as much.
  static const _twinGrowth = (x: 10.0, y: 4.0);

  /// Room between pieces: more than a player is wide and tall, so there is
  /// always a way between them.
  static const _room = 28.0;

  /// Room between the cover and the top and bottom walls, and between a
  /// half's cover and the middle line.
  static const _edgeRoom = 10.0;
  static const _middleRoom = 16.0;

  /// How many spots to try for a piece, and for its twin.
  static const _tries = 40;
  static const _twinTries = 10;

  /// At night: how many twins of lamps stand about the arena, how far from
  /// the cover and from each other.
  static const _lampTwins = 2;
  static const _lampRoom = 10.0;
  static const _lampSpread = 120.0;

  final Setting setting;

  /// Each piece of cover and its top-left corner.
  final List<(CommonObjectAsset, Vector2)> cover;

  /// Seeds when what runs on the setting's rails comes and goes, if it has
  /// rails.
  final int timetable;

  /// Whether the fight is at night, and where the lamps lit about the arena
  /// then stand: their top-left corners.
  final bool night;
  final List<Vector2> lamps;

  BattleMap(this.setting, this.cover,
      {this.timetable = 0, this.night = false, this.lamps = const []});

  /// A map of [setting]'s cover for an arena of [size], laid out by
  /// [random]: the same seed lays out the same map. At [night] lamps stand
  /// about it too, in twins like the cover, laid out after it, so the cover
  /// is the same by day and by night.
  factory BattleMap.generate(Random random,
          {required Setting setting,
          required Vector2 size,
          bool night = false}) =>
      _Layout(random, setting, size).build(night: night);
}

/// Lays out a [BattleMap], keeping the cover apart, away from where the
/// teams start and the powder out of their reach.
class _Layout {
  final Random _random;
  final Setting _setting;
  final double _width;
  final double _height;

  final List<(CommonObjectAsset, Vector2)> _cover = [];

  /// The setting's cover that bullets only chip, and what they break.
  late final _hardCover = [
    for (final kind in _setting.cover)
      if (!kind.isBreakable) kind,
  ];
  late final _softCover = [
    for (final kind in _setting.cover)
      if (kind.isBreakable) kind,
  ];

  /// Where any player can start, and the room kept around it.
  final List<Rect> _starts;
  late final _startRooms = [
    for (final start in _starts) start.inflate(Battle.teamMargin),
  ];

  /// The ground the setting's rails take, if it has any.
  final Rect? _rails;

  _Layout(this._random, this._setting, Vector2 size)
      : _width = size.x,
        _height = size.y,
        _starts = Battle.everyStart(size.x),
        _rails = _setting.railway?.bandIn(size);

  BattleMap build({bool night = false}) {
    final twins = _between(BattleMap._twins);
    final hard = _between(BattleMap._hardTwins);
    final powder = _random.nextInt(_setting.powder + 1);
    final middle = _between(BattleMap._middle);

    // The first hard twins go in first, on an empty arena, so they always
    // find room; the middle line next, each piece of another kind, then the
    // rest in any order.
    _placeTwins(_hardCover);
    final middleKinds = _setting.coverKinds.toList();
    for (var i = 0; i < middle && middleKinds.isNotEmpty; i++) {
      _placeMiddle(middleKinds.removeAt(_random.nextInt(middleKinds.length)));
    }
    final rest = [
      for (var i = 1; i < hard; i++) _hardCover,
      for (var i = 0; i < powder; i++) [CommonObjectAsset.powderBarrel],
      for (var i = hard + powder; i < twins; i++) _softCover,
    ]..shuffle(_random);
    rest.forEach(_placeTwins);

    final timetable = _rails == null ? 0 : _random.nextInt(1 << 31);
    return BattleMap(_setting, _cover,
        timetable: timetable, night: night, lamps: night ? _lamps() : []);
  }

  /// Lamps in twins, one on each half where a mirror would about put the
  /// other, apart from each other, the cover, the rails and where the
  /// teams start.
  List<Vector2> _lamps() {
    final kind = _setting.lamp;
    final lamps = <Vector2>[];
    for (var twins = 0; twins < BattleMap._lampTwins; twins++) {
      for (var attempt = 0; attempt < BattleMap._tries; attempt++) {
        final spot = Vector2(_anyColumn(kind, onLeft: true), _anyRow(kind));
        final twin = _twinSpot(kind, spot, kind);
        if (_lampFits(kind, spot, lamps) &&
            _lampFits(kind, twin, [...lamps, spot])) {
          lamps.addAll([spot, twin]);
          break;
        }
      }
    }
    return lamps;
  }

  bool _lampFits(CommonObjectAsset kind, Vector2 spot, List<Vector2> lamps) {
    final footprint = kind.footprintAt(spot);
    final withRoom = footprint.inflate(BattleMap._lampRoom);
    final rails = _rails;
    return !_cover.any(
            (piece) => withRoom.overlaps(piece.$1.footprintAt(piece.$2))) &&
        !(rails != null && withRoom.overlaps(rails)) &&
        !_startRooms.any(footprint.overlaps) &&
        lamps.every((lamp) => lamp.distanceTo(spot) > BattleMap._lampSpread);
  }

  int _between(({int least, int most}) range) =>
      range.least + _random.nextInt(range.most - range.least + 1);

  /// A piece of [kind] on the middle line, somewhere up or down it.
  void _placeMiddle(CommonObjectAsset kind) {
    final x = (_width / 2 - kind.hitbox.$1 / 2).roundToDouble();
    for (var attempt = 0; attempt < BattleMap._tries; attempt++) {
      final spot = Vector2(x, _anyRow(kind));
      if (_fits(kind, spot)) {
        _cover.add((kind, spot));
        return;
      }
    }
  }

  /// A piece of a kind from [pool] on a random half and its twin on the
  /// other, of a kind from [pool] like it. Left out when either finds no
  /// room.
  void _placeTwins(List<CommonObjectAsset> pool) {
    final kind = CommonObjectAsset.randomOf(pool, _random);
    final twin = _twinOf(kind, pool);
    final onLeft = _random.nextBool();
    for (var attempt = 0; attempt < BattleMap._tries; attempt++) {
      final spot = Vector2(_anyColumn(kind, onLeft: onLeft), _anyRow(kind));
      if (!_fits(kind, spot)) {
        continue;
      }

      for (var tryTwin = 0; tryTwin < BattleMap._twinTries; tryTwin++) {
        final twinSpot = _twinSpot(kind, spot, twin);
        if (_fits(twin, twinSpot, besides: kind.footprintAt(spot))) {
          _cover
            ..add((kind, spot))
            ..add((twin, twinSpot));
          return;
        }
      }
    }
  }

  /// A kind from [pool] that covers about as much as [kind] and breaks the
  /// same way, maybe [kind] itself.
  CommonObjectAsset _twinOf(
          CommonObjectAsset kind, List<CommonObjectAsset> pool) =>
      CommonObjectAsset.randomOf([
        for (final other in pool)
          if (other.isBreakable == kind.isBreakable &&
              other.explodes == kind.explodes &&
              (other.hitbox.$1 - kind.hitbox.$1).abs() <=
                  BattleMap._twinGrowth.x &&
              (other.hitbox.$2 - kind.hitbox.$2).abs() <=
                  BattleMap._twinGrowth.y)
            other,
      ], _random);

  /// Where [twin] of the piece of [kind] at [spot] could stand on the other
  /// half: near where a mirror would put it.
  Vector2 _twinSpot(
      CommonObjectAsset kind, Vector2 spot, CommonObjectAsset twin) {
    final mirroredCentre = _width - spot.x - kind.hitbox.$1 / 2;
    final shift = BattleMap._twinShift;
    final x = mirroredCentre -
        twin.hitbox.$1 / 2 +
        _random.between(-shift.x, shift.x);
    final y = spot.y +
        kind.hitbox.$2 -
        twin.hitbox.$2 +
        _random.between(-shift.y, shift.y);
    final (left, right) = _columns(twin, onLeft: mirroredCentre < _width / 2);
    final (top, bottom) = _rows(twin);
    return Vector2(x.clamp(left, right).roundToDouble(),
        y.clamp(top, bottom).roundToDouble());
  }

  double _anyColumn(CommonObjectAsset kind, {required bool onLeft}) {
    final (left, right) = _columns(kind, onLeft: onLeft);
    return _random.between(left, right).roundToDouble();
  }

  double _anyRow(CommonObjectAsset kind) {
    final (top, bottom) = _rows(kind);
    return _random.between(top, bottom).roundToDouble();
  }

  /// How far left and right the top-left corner of a piece of [kind] may
  /// go on its half.
  (double, double) _columns(CommonObjectAsset kind, {required bool onLeft}) {
    final wall = _setting.wallRoom;
    final middle = BattleMap._middleRoom;
    final width = kind.hitbox.$1;
    return onLeft
        ? (wall, _width / 2 - middle - width)
        : (_width / 2 + middle, _width - wall - width);
  }

  /// How far up and down the top-left corner of a piece of [kind] may go.
  (double, double) _rows(CommonObjectAsset kind) =>
      (BattleMap._edgeRoom, _height - BattleMap._edgeRoom - kind.hitbox.$2);

  /// Whether a piece of [kind] fits at [spot]: apart from the cover placed,
  /// from [besides] and from the rails, clear of where the teams start and,
  /// if it is powder, too far from them to hurt anyone there.
  bool _fits(CommonObjectAsset kind, Vector2 spot, {Rect? besides}) {
    final footprint = kind.footprintAt(spot);
    final withRoom = footprint.inflate(BattleMap._room);
    final rails = _rails;
    if (_cover.any(
            (piece) => withRoom.overlaps(piece.$1.footprintAt(piece.$2))) ||
        (besides != null && withRoom.overlaps(besides)) ||
        (rails != null && withRoom.overlaps(rails)) ||
        _startRooms.any(footprint.overlaps)) {
      return false;
    }
    return !kind.explodes ||
        !_starts.any((start) => Blast.reaches(start, footprint.center));
  }
}
