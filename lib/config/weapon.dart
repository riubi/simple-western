import 'dart:math';
import 'dart:ui';

import 'package:simple_western/audio/game_audio.dart';

/// The guns fighters carry. Each is drawn in sheets of its own, laid over
/// the fighter's frame for frame by tool/sprites/generate.py, so any
/// fighter can carry any gun. The frames are the fighter's: five for a
/// shot and three for a reload.
enum Weapon {
  /// Five shots, one bullet each, that carry across the street.
  revolver(
    clipSize: 5,
    twoHanded: false,
    shootTimes: [.15, .15, .05, .05, .05],
    reloadTimes: [.15, .075, .075],
    muzzle: (reach: 24, height: 12),
    breech: (reach: 15, height: 11),
    pellets: [0],
    range: (least: 400, extra: 250),
    reach: 280,
    shotSounds: Sound.shots,
    roundColor: Color(0xFFFFFF00),
    casingColor: Color(0xFFE8B84A),
  ),

  /// Two barrels of buckshot. Each shot is a fan of three pellets: close
  /// up all of them hit, for half of a fighter's hit points, so two shots
  /// kill; a little further only the middle one does, and the fan drops in
  /// the sand well short of a revolver's reach. Slow to fire and to load,
  /// it pays off only for one who gets close.
  shotgun(
    clipSize: 2,
    twoHanded: true,
    shootTimes: [.25, .2, .05, .15, .15],
    reloadTimes: [.2, .15, .15],
    muzzle: (reach: 30, height: 12),
    breech: (reach: 11, height: 12),
    pellets: [-.14, 0, .14],
    range: (least: 170, extra: 60),
    reach: 110,
    shotSounds: [Sound.shotgun],
    roundColor: Color(0xFFD8402F),
    casingColor: Color(0xFFB8352B),
  );

  const Weapon({
    required this.clipSize,
    required this.twoHanded,
    required this.shootTimes,
    required this.reloadTimes,
    required this.muzzle,
    required this.breech,
    required this.pellets,
    required this.range,
    required this.reach,
    required this.shotSounds,
    required this.roundColor,
    required this.casingColor,
  });

  /// Rounds a full gun holds.
  final int clipSize;

  /// Whether the fighter shoots it in both hands, as a long gun, and so
  /// takes its two-handed shot sheet.
  final bool twoHanded;

  /// How long each frame of the shot shows, in seconds: drawing, aiming,
  /// firing, the kick and back to aiming. A shot repeats from the aim.
  final List<double> shootTimes;

  /// How long each frame of the reload shows: raising the gun, then a round
  /// from the belt into it. A reload repeats from the belt, a round a time.
  final List<double> reloadTimes;

  /// Where the aimed gun's muzzle and, during a reload, its open cylinder
  /// or breech are drawn, ahead of the middle of the body and down from its
  /// top.
  final ({double reach, double height}) muzzle;
  final ({double reach, double height}) breech;

  /// One for every pellet a shot fires, or for its one bullet: how far it
  /// strays up or down for every unit it flies across. Fixed rather than
  /// random, so every screen in an online game fires the same fan.
  final List<double> pellets;

  /// How far a bullet or pellet flies: the least, and up to this much more,
  /// rolled for each by [rollDistance].
  final ({double least, int extra}) range;

  /// How far off a shot is worth firing: bots come this close to shoot.
  final double reach;

  /// The shot's samples, mostly the last one.
  final List<Sound> shotSounds;

  /// A round in the clip bar, and a spent one dropped by a reload.
  final Color roundColor;
  final Color casingColor;

  /// How far one of a shot's bullets or pellets flies, rolled from
  /// [random]. Seeded by the shot, it rolls the same on every screen.
  double rollDistance(Random random) =>
      range.least + random.nextInt(range.extra);

  /// The gun's sheet for one of the fighter's animations.
  String sheet(String animation) => 'weapons/$name-$animation.png';
}
