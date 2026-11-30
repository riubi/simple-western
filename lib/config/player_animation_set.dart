import 'package:flame/components.dart';

/// The characters fighters can look like. Their sheets are drawn by
/// tool/sprites/generate.py.
enum Fighter { drifter, outlaw, sheriff, bandit, ranger }

class PlayerAnimationSet {
  /// The sheets' frames are 32x32 art pixels.
  static final Vector2 size = Vector2.all(32);

  /// How long each frame of an animation shows, in seconds.
  static const idleTimes = [.7, .5];
  static const runTimes = [.09, .09, .09, .09, .09, .09];

  /// Drawing, aiming, firing, the kick and back to aiming. A shot repeats
  /// from the aim, so the next one leaves .3s after the last.
  static const shootTimes = [.15, .15, .05, .05, .05];

  /// Raising the gun, then a cartridge from the belt into the cylinder. A
  /// reload repeats from the belt, one cartridge every .15s.
  static const reloadTimes = [.15, .075, .075];

  /// Hit, staggering, the knees, falling, on the ground and still.
  static const deathTimes = [.12, .14, .18, .1, .12, .3];

  /// Frame of the shooting animation the bullet leaves on.
  static const shotFrame = 2;

  /// Running frames on which a foot lands and kicks up dust.
  static const stepFrames = {0, 3};

  /// Death frame on which the body hits the ground.
  static const fallFrame = 4;

  final (String asset, SpriteAnimationData data) standingData;
  final (String asset, SpriteAnimationData data) goingData;
  final (String asset, SpriteAnimationData data) deathData;
  final (String asset, SpriteAnimationData data) shootingData;
  final (String asset, SpriteAnimationData data) reloadData;

  PlayerAnimationSet({
    required this.standingData,
    required this.goingData,
    required this.deathData,
    required this.shootingData,
    required this.reloadData,
  });

  factory PlayerAnimationSet.of(Fighter fighter) => PlayerAnimationSet(
        standingData: (_asset(fighter, 'idle'), _data(idleTimes, loop: true)),
        goingData: (_asset(fighter, 'run'), _data(runTimes, loop: true)),
        deathData: (_asset(fighter, 'death'), _data(deathTimes)),
        shootingData: (_asset(fighter, 'shoot'), _data(shootTimes)),
        reloadData: (_asset(fighter, 'reload'), _data(reloadTimes)),
      );

  /// Every animation's sheet and frames.
  List<(String asset, SpriteAnimationData data)> get all =>
      [standingData, goingData, deathData, shootingData, reloadData];

  static String _asset(Fighter fighter, String animation) =>
      'fighters/${fighter.name}-$animation.png';

  static SpriteAnimationData _data(List<double> stepTimes,
          {bool loop = false}) =>
      SpriteAnimationData.variable(
        amount: stepTimes.length,
        stepTimes: stepTimes,
        textureSize: size,
        loop: loop,
      );
}
