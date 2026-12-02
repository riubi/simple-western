import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/pierceable.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/config/common_object_asset.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/scenery.dart';

/// A tall mirror in a gilt frame standing past a saloon's side wall. The
/// first bullet through its glass breaks it: the glass showers down, and
/// the dark backing shows but for a few shards.
class Mirror extends Scenery with Pierceable, HasGameReference<GameApp> {
  /// Where the glass is, in its image's art pixels, as
  /// tool/sprites/saloon.py draws it: each is 2 of the arena's units.
  static const _glass = Rect.fromLTWH(3, 4, 8, 19);
  static const _artPixel = 2.0;

  /// How many bursts of shards the glass breaks into.
  static const _bursts = 5;

  final Random _random = Random();
  late final Sprite _broken;
  bool _whole = true;

  Mirror(Vector2 position) : super(position, CommonObjectAsset.mirror);

  bool get isWhole => _whole;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _broken = await Sprite.load(asset.brokenAsset);
    final drawn = spriteComponent;
    if (drawn != null) {
      // Broken in the middle of a fight, too late to bake its shadow then.
      Shadowable.prepare(_broken.image, _broken.srcSize, drawn.size);
    }
  }

  /// Where the glass is, in the arena.
  Rect get glass {
    final drawn = position + (spriteComponent?.position ?? Vector2.zero());
    return Rect.fromLTWH(
      drawn.x + _glass.left * _artPixel,
      drawn.y + _glass.top * _artPixel,
      _glass.width * _artPixel,
      _glass.height * _artPixel,
    );
  }

  @override
  Rect? get pierceZone => _whole ? glass : null;

  /// Breaks the glass, struck by a bullet flying in [direction].
  @override
  void pierce(double direction) {
    if (!_whole) {
      return;
    }
    _whole = false;
    spriteComponent?.sprite = _broken;
    game.audio.play(Sound.glass);
    final pane = glass;
    for (var i = 0; i < _bursts; i++) {
      parent?.add(PixelEffects.glass(
        Vector2(pane.left + _random.nextDouble() * pane.width,
            pane.top + pane.height * (i + _random.nextDouble()) / _bursts),
        direction,
        priority: priority + 1,
      ));
    }
  }
}
