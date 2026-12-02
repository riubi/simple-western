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
import 'package:simple_western/scene/darkness.dart';

/// A lamp lit at night, a street lamp or a lantern on a post, its light
/// flickering a little. Players walk past it and bullets fly by, but one
/// through its glass breaks it, and it goes dark.
class Lantern extends Scenery with Glow, HasGameReference<GameApp>, Pierceable {
  /// How far its light reaches, and how much and how often it flickers.
  static const _reach = 90.0;
  static const _flicker = 3.0;
  static const _flickerTime = .12;

  /// Where the glass is on each kind of lamp, in its art's pixels from the
  /// top-left of its image: each is 2 of the arena's units.
  static const _glass = {
    CommonObjectAsset.lamp: Rect.fromLTWH(1, 1, 3, 4),
    CommonObjectAsset.lantern: Rect.fromLTWH(4, 5, 3, 3),
  };
  static const _artPixel = 2.0;

  final Random _random = Random();
  late final Sprite _out;
  bool _lit = true;
  double _sinceFlicker = 0;
  double _reachNow = _reach;

  /// A lit lamp of [asset]'s kind: a street lamp or a lantern.
  Lantern(super.position, super.asset)
      : assert(_glass.containsKey(asset), '$asset is no lamp');

  bool get isLit => _lit;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _out = await Sprite.load(asset.outAsset);
    // Worked out again now the lamp is drawn where it stands.
    _glassAt = null;
    final drawn = spriteComponent;
    if (drawn != null) {
      // Shot out in the middle of a fight, too late to bake its shadow then.
      Shadowable.prepare(_out.image, _out.srcSize, drawn.size);
    }
  }

  /// Where the glass is, in the arena: once drawn, it doesn't move.
  Rect get glass => _glassAt ??= _whereGlass();
  Rect? _glassAt;

  Rect _whereGlass() {
    final art = _glass[asset]!;
    final drawn = position + (spriteComponent?.position ?? Vector2.zero());
    return Rect.fromLTWH(
      drawn.x + art.left * _artPixel,
      drawn.y + art.top * _artPixel,
      art.width * _artPixel,
      art.height * _artPixel,
    );
  }

  @override
  Rect? get pierceZone => _lit ? glass : null;

  @override
  void pierce(double direction) => shatter(direction);

  /// Breaks the glass with a bullet flying in [direction] (1 right, -1
  /// left): it tinkles down, and the lamp goes dark.
  void shatter(double direction) {
    if (!_lit) {
      return;
    }
    _lit = false;
    spriteComponent?.sprite = _out;
    game.audio.play(Sound.glass, volume: .7);
    final at = glass.center;
    parent?.add(PixelEffects.glass(Vector2(at.dx, at.dy), direction,
        priority: priority + 1));
  }

  @override
  Offset? get glowCentre => _lit ? glass.center : null;

  @override
  double get glowRadius => _reachNow;

  @override
  void update(double dt) {
    super.update(dt);

    _sinceFlicker += dt;
    if (_sinceFlicker >= _flickerTime) {
      _sinceFlicker = 0;
      _reachNow = _reach - _random.nextDouble() * _flicker;
    }
  }
}
