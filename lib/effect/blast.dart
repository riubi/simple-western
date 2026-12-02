import 'dart:ui';

import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/pierceable.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/behavioral/skittish.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/breakable_object.dart';
import 'package:simple_western/object/explosive_object.dart';
import 'package:simple_western/object/ground_decal.dart';
import 'package:simple_western/scene/darkness.dart';
import 'package:simple_western/scene/match.dart';

/// A powder blast, as a powder barrel's or a stick of dynamite's: everyone
/// near is hurt, the cover around takes a beating, the powder nearby goes
/// up a moment later, the glass near shatters, and the bang frightens every
/// crow and horse about.
abstract final class Blast {
  /// How far from its middle the blast reaches.
  static const radius = 52.0;

  /// What the blast takes from whatever is up to each distance from its
  /// middle: half a fighter's health right by it, little at the edge.
  static const _rings = [(14.0, 3), (33.0, 2), (radius, 1)];

  /// How long a blast takes to set off the powder near it, so a row of
  /// barrels goes up one after another.
  static const _chainDelay = .15;

  /// How far a blast lights up the night, and for how long.
  static const _lightReach = 170.0;
  static const _lightTime = .5;

  /// The soot a blast leaves, which whatever sets one off loads first, how
  /// far up from the ground its middle lies, and how many stay on the
  /// ground at most: the oldest go first.
  static const scorchAsset = 'objects/scorch.png';
  static const _scorchRise = 2.0;
  static const _mostScorches = 12;

  /// Whether a blast at [centre] reaches what stands on [ground].
  static bool reaches(Rect ground, Offset centre) =>
      damageAt(ground.distanceTo(centre)) > 0;

  /// What the blast takes from something [distance] from its middle.
  static int damageAt(double distance) {
    for (final (reach, damage) in _rings) {
      if (distance <= reach) {
        return damage;
      }
    }
    return 0;
  }

  /// Sets off a blast in [arena] whose middle is [centre], leaving a
  /// scorch on the [ground] under it. What blows up, [source], is spared:
  /// it is gone already.
  static void setOff(
    Component arena, {
    required Offset centre,
    required double ground,
    required GameApp game,
    Component? source,
  }) {
    final scorch = Sprite(Flame.images.fromCache(scorchAsset));
    final scorches = [
      for (final decal in arena.children.query<GroundDecal>())
        if (decal.sprite?.image == scorch.image) decal,
    ];
    for (final old
        in scorches.take(max(0, scorches.length + 1 - _mostScorches))) {
      old.removeFromParent();
    }

    final scorchSize = scorch.originalSize / 2;
    arena
      // Under a wreck, which goes down after it.
      ..add(GroundDecal.of(
        scorch,
        // Whole units keep the pixels even.
        Vector2(
          (centre.dx - scorchSize.x / 2).roundToDouble(),
          (ground - _scorchRise - scorchSize.y / 2).roundToDouble(),
        ),
      ))
      ..add(PixelEffects.explosion(Vector2(centre.dx, centre.dy),
          radius: radius, priority: Prioritized.overArena));
    game.audio.play(Sound.explosion);
    Darkness.flash(arena, centre, radius: _lightReach, time: _lightTime);
    arena.findParent<Match>()?.shake(Match.blastShake);

    final at = Vector2(centre.dx, centre.dy);
    // A copy: whatever the blast breaks leaves the arena.
    for (final child in List.of(arena.children)) {
      switch (child) {
        case Player():
          _hurt(child, centre);
        case ExplosiveObject():
          if (child != source && reaches(child.footprint, centre)) {
            arena.add(TimerComponent(
              period: _chainDelay,
              removeOnFinish: true,
              onTick: child.detonate,
            ));
          }
        case BreakableObject():
          _batter(child, centre);
        // The glass near it shatters.
        case Pierceable(:final pierceZone?) when reaches(pierceZone, centre):
          child.pierce(_awayFrom(centre, pierceZone));
        // A bang that loud carries over the whole arena, and past it.
        case Skittish():
          child.startle(at);
      }
    }
  }

  /// What the blast at [centre] takes from what stands on [ground].
  static int _damageAt(Rect ground, Offset centre) =>
      damageAt(ground.distanceTo(centre));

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
