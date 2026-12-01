import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/breakable_object.dart';
import 'package:simple_western/object/crow.dart';
import 'package:simple_western/object/ground_decal.dart';
import 'package:simple_western/scene/match.dart';

/// Cover full of powder, such as a barrel. Bullets wear it down as they do
/// other cover, but it breaks with a blast: everyone near is hurt, the cover
/// around takes a beating, and the powder nearby goes up a moment later.
class ExplosiveObject extends BreakableObject with HasGameReference<GameApp> {
  /// How far from its middle the blast reaches.
  static const blastRadius = 44.0;

  /// What the blast takes from whatever is up to each distance from its
  /// middle: half a fighter's health right by it, little at the edge.
  static const _blastRings = [(12.0, 3), (28.0, 2), (blastRadius, 1)];

  /// How long a blast takes to set off the powder near it, so a row of
  /// barrels goes up one after another.
  static const _chainDelay = .15;

  static const _scorchAsset = 'objects/scorch.png';

  /// How far up from the prop's bottom the middle of its soot lies.
  static const _scorchRise = 2.0;

  late final Sprite _scorch;

  ExplosiveObject(super.position, super.asset);

  /// What the blast takes from something [distance] from its middle.
  static int blastDamage(double distance) {
    for (final (reach, damage) in _blastRings) {
      if (distance <= reach) {
        return damage;
      }
    }
    return 0;
  }

  @override
  Future<void> onLoad() async {
    final scorch = Sprite.load(_scorchAsset);
    await super.onLoad();
    _scorch = await scorch;
  }

  /// Blows the prop up at once, as a blast next to it does.
  void detonate() {
    if (!eliminated && isMounted) {
      damage(hp);
    }
  }

  @override
  void onEliminating() {
    _blast(parent!);
    super.onEliminating();
  }

  void _blast(Component arena) {
    final ground = footprint;
    final centre = ground.center;
    final scorchSize = _scorch.originalSize / 2;
    arena
      // Under the wreck, which goes down after it.
      ..add(GroundDecal.of(
        _scorch,
        // Whole units keep the pixels even.
        Vector2(
          (centre.dx - scorchSize.x / 2).roundToDouble(),
          (ground.bottom - _scorchRise - scorchSize.y / 2).roundToDouble(),
        ),
      ))
      ..add(PixelEffects.explosion(Vector2(centre.dx, centre.dy),
          radius: blastRadius, priority: Prioritized.overArena));
    game.audio.play(Sound.explosion);
    findParent<Match>()?.shake(Match.blastShake);

    // A copy: whatever the blast breaks leaves the arena.
    for (final child in List.of(arena.children)) {
      switch (child) {
        case Player():
          _hurt(child, centre);
        case ExplosiveObject():
          if (child != this && _damageAt(child.footprint, centre) > 0) {
            arena.add(TimerComponent(
              period: _chainDelay,
              removeOnFinish: true,
              onTick: child.detonate,
            ));
          }
        case BreakableObject():
          _batter(child, centre);
        // A bang that loud carries over the whole arena.
        case Crow():
          child.startle(Vector2(centre.dx, centre.dy));
      }
    }
  }

  /// What the blast at [centre] takes from what stands on [ground].
  static int _damageAt(Rect ground, Offset centre) =>
      blastDamage(ground.distanceTo(centre));

  static void _hurt(Player player, Offset centre) {
    final body = player.footprint;
    final damage = _damageAt(body, centre);
    if (player.eliminated || damage == 0) {
      return;
    }

    player.flinch(_awayFrom(centre, body));
    // As with bullets, a player takes damage only on its owner's screen; the
    // owner's report syncs the hit points here.
    if (!player.isRemote) {
      player.damage(damage);
    }
  }

  static void _batter(BreakableObject prop, Offset centre) {
    final ground = prop.footprint;
    final damage = _damageAt(ground, centre);
    if (prop.eliminated || damage == 0) {
      return;
    }

    prop
      ..flinch(_awayFrom(centre, ground))
      ..damage(damage);
  }

  /// 1 when [target] is right of the blast at [centre], -1 when left.
  static double _awayFrom(Offset centre, Rect target) =>
      target.center.dx < centre.dx ? -1 : 1;
}
