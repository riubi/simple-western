import 'dart:ui';

import 'package:flame/components.dart';

/// Rails laid over an arena, and what runs on them.
enum Railway {
  /// The railroad across the arena, through the middle of it: now and then
  /// a train comes through, and about every other one stops at the station
  /// a while.
  railroad;

  /// Where the railroad runs across the arena, under its trains: clear of
  /// the first two rows where the teams start, through the third.
  static const railroadTop = 150.0;
  static const railroadBottom = 190.0;

  /// The ground the rails and what runs on them take, in an arena of
  /// [size]: no cover, plant or crow is put there.
  Rect bandIn(Vector2 size) => switch (this) {
        railroad => Rect.fromLTRB(0, railroadTop, size.x, railroadBottom),
      };
}
