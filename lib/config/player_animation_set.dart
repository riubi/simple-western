import 'package:flame/components.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/config/weapon.dart';

/// The characters fighters can look like. Their sheets are drawn by
/// tool/sprites/generate.py, once in each team's colours.
enum Fighter { drifter, outlaw, sheriff, bandit, ranger }

/// Who a fighter's sheets show: the character, in its team's colours.
typedef _Look = ({Fighter fighter, Team team});

/// One of a fighter's animations: its sheet, the gun's sheet drawn over it
/// frame for frame, unless the gun is gone, and the frames' timing.
typedef AnimationSheets = ({
  String fighter,
  String? gun,
  SpriteAnimationData data,
});

class PlayerAnimationSet {
  /// The sheets' frames are 32x32 art pixels.
  static final Vector2 size = Vector2.all(32);

  /// How long each frame of an animation shows, in seconds. A shot and a
  /// reload take as long as the gun's.
  static const idleTimes = [.7, .5];
  static const runTimes = [.09, .09, .09, .09, .09, .09];

  /// Hit, staggering, the knees, falling, on the ground and still.
  static const deathTimes = [.12, .14, .18, .1, .12, .3];

  /// Frame of the shooting animation the bullet leaves on.
  static const shotFrame = 2;

  /// Running frames on which a foot lands and kicks up dust.
  static const stepFrames = {0, 3};

  /// Death frame on which the body hits the ground.
  static const fallFrame = 4;

  final Weapon weapon;
  final Team team;
  final AnimationSheets standing;
  final AnimationSheets going;
  final AnimationSheets death;
  final AnimationSheets shooting;
  final AnimationSheets reload;

  PlayerAnimationSet({
    required this.weapon,
    required this.team,
    required this.standing,
    required this.going,
    required this.death,
    required this.shooting,
    required this.reload,
  });

  /// [fighter] in [team]'s colours, carrying [weapon]. The fighter drops
  /// it as it dies.
  factory PlayerAnimationSet.of(Fighter fighter,
      {required Team team, Weapon weapon = Weapon.revolver}) {
    final look = (fighter: fighter, team: team);
    return PlayerAnimationSet(
      weapon: weapon,
      team: team,
      standing: _sheets(look, weapon, 'idle', idleTimes, loop: true),
      going: _sheets(look, weapon, 'run', runTimes, loop: true),
      death: (
        fighter: _fighterSheet(look, 'death'),
        gun: null,
        data: _data(deathTimes),
      ),
      shooting: _sheets(look, weapon, 'shoot', weapon.shootTimes,
          pose: weapon.twoHanded ? 'shoot-two-handed' : null),
      reload: _sheets(look, weapon, 'reload', weapon.reloadTimes),
    );
  }

  /// Every animation's sheets and frames.
  List<AnimationSheets> get all => [standing, going, death, shooting, reload];

  /// The sheets of an [animation], the fighter's in its [pose] of it if it
  /// has one for the gun.
  static AnimationSheets _sheets(
          _Look look, Weapon weapon, String animation, List<double> stepTimes,
          {bool loop = false, String? pose}) =>
      (
        fighter: _fighterSheet(look, pose ?? animation),
        gun: weapon.sheet(animation),
        data: _data(stepTimes, loop: loop),
      );

  static String _fighterSheet(_Look look, String animation) =>
      'fighters/${look.fighter.name}-${look.team.colorName}-$animation.png';

  static SpriteAnimationData _data(List<double> stepTimes,
          {bool loop = false}) =>
      SpriteAnimationData.variable(
        amount: stepTimes.length,
        stepTimes: stepTimes,
        textureSize: size,
        loop: loop,
      );
}
