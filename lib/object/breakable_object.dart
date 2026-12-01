import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:simple_western/behavioral/damageable.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/object/ground_decal.dart';

/// Cover that bullets and blasts wear down: it flinches at each hit, looks
/// battered after a few and breaks at the last, leaving a wreck on the
/// ground that players walk over and bullets fly past.
class BreakableObject extends CommonObject with Damageable {
  static const _flinchDistance = 1.0;
  static const _flinchTime = .04;
  static const _flinchReturnTime = .08;

  late final Sprite _damaged;
  late final Sprite _wreck;

  BreakableObject(super.position, super.asset);

  /// Whether a prop with [hp] of its [maxHp] left looks battered: once a
  /// third of the bullets it takes have hit it.
  static bool looksDamaged(int hp, int maxHp) => hp <= maxHp * 2 ~/ 3;

  @override
  int get maxHp => asset.maxHp!;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _damaged = await Sprite.load(asset.damagedAsset);
    _wreck = await Sprite.load(asset.wreckAsset);
    // The battered sprite shows in the middle of a fight, too late to bake
    // its shadow then.
    final drawn = spriteComponent;
    if (drawn != null) {
      Shadowable.prepare(_damaged.image, _damaged.srcSize, drawn.size);
    }

    addDamageListener(_showDamage);
  }

  /// Shows a hit by a bullet flying, or a blast pushing, in [direction] (1
  /// right, -1 left): the prop is pushed back a little. The push ends where it started, so hits
  /// that overlap add up and still leave the prop in place.
  void flinch(double direction) => spriteComponent?.add(MoveByEffect(
        Vector2(direction * _flinchDistance, 0),
        EffectController(
            duration: _flinchTime, reverseDuration: _flinchReturnTime),
      ));

  void _showDamage(int hp) {
    if (hp > 0 && looksDamaged(hp, maxHp)) {
      // The battered sprite is as big as the whole one, so only the image
      // changes and a running flinch carries on.
      spriteComponent?.sprite = _damaged;
    }
  }

  @override
  void onEliminating() {
    super.onEliminating();

    final arena = parent;
    final drawn = spriteComponent;
    if (arena != null && drawn != null) {
      final wreckSize = _wreck.originalSize / 2;
      arena
        ..add(GroundDecal.of(
          _wreck,
          // Whole units keep the pixels even.
          Vector2(
            (position.x + size.x / 2 - wreckSize.x / 2).roundToDouble(),
            (position.y + size.y - wreckSize.y).roundToDouble(),
          ),
        ))
        ..add(PixelEffects.debris(
          position + drawn.position + drawn.size / 2,
          asset.chipColor,
          width: drawn.size.x,
          priority: priority,
        ));
    }
    removeFromParent();
  }
}
