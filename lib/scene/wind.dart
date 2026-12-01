import 'dart:math';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/between.dart';
import 'package:simple_western/object/tumbleweed.dart';

/// Now and then a gust rolls a tumbleweed across the arena, left to right
/// as the clouds drift. Each screen has its own wind: what it blows about is only
/// for the eye.
class Wind extends PositionComponent {
  /// When the first tumbleweed comes, how long between them and how fast
  /// they roll, at least and at most.
  static const _firstGust = (2.0, 6.0);
  static const _betweenGusts = (7.0, 15.0);
  static const _speed = (70.0, 120.0);

  /// How far past the walls a tumbleweed starts and ends: out of sight
  /// under the shade outside.
  static const _offside = 40.0;

  /// Room kept from the arena's top and bottom edges.
  static const _edgeRoom = 16.0;

  final Random _random = Random();
  late double _nextGust = _pick(_firstGust);

  /// Blows over an arena [size] big.
  Wind(Vector2 size) : super(size: size);

  @override
  void update(double dt) {
    _nextGust -= dt;
    if (_nextGust <= 0) {
      _nextGust = _pick(_betweenGusts);
      _blow();
    }

    super.update(dt);
  }

  void _blow() {
    final y = _random.between(_edgeRoom, size.y - _edgeRoom);
    parent?.add(Tumbleweed(
      Vector2(-_offside, y.roundToDouble()),
      speed: _pick(_speed),
      until: size.x + _offside,
      random: _random,
    ));
  }

  double _pick((double, double) range) => _random.between(range.$1, range.$2);
}
