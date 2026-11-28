import 'package:flame/components.dart';

class PlayerAnimationSet {
  static final Vector2 size = Vector2.all(192);

  /// Frame of the shooting animation with the gun fully drawn. The bullet
  /// leaves on it.
  static const shotFrame = 2;

  /// Walking frames on which a foot lands and kicks up dust.
  static const stepFrames = {0, 2};

  /// Death frame on which the body hits the ground.
  static const fallFrame = 3;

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

  static PlayerAnimationSet firstSkin() => _defSkin(
        'fighters/player-1.png',
        'fighters/player-1-going.png',
        'fighters/player-1-death.png',
        'fighters/player-1-shooting.png',
      );

  static PlayerAnimationSet secondSkin() => _defSkin(
        'fighters/player-2.png',
        'fighters/player-2-going.png',
        'fighters/player-2-death.png',
        'fighters/player-2-shooting.png',
      );

  /// There is no reload sheet yet, so reloading holds the first shooting
  /// frame, with the gun low, instead of raising the gun as if to aim.
  static PlayerAnimationSet _defSkin(String standingAsset, String goingAsset,
          String deathAsset, String shootingAsset) =>
      PlayerAnimationSet(
          standingData: (standingAsset, _defData(4, 0.3, true)),
          goingData: (goingAsset, _defData(4, 0.2, true)),
          deathData: (deathAsset, _defData(4, 0.3, false)),
          shootingData: (shootingAsset, _defData(3, 0.15, false)),
          reloadData: (shootingAsset, _heldFrame(0, 2, 0.15)));

  static SpriteAnimationData _defData(int frames, double stepTime, bool loop) =>
      SpriteAnimationData.sequenced(
          amount: frames, textureSize: size, stepTime: stepTime, loop: loop);

  /// Shows one frame of a sheet for [frames] steps.
  static SpriteAnimationData _heldFrame(
          int frame, int frames, double stepTime) =>
      SpriteAnimationData(
        [
          for (var i = 0; i < frames; i++)
            SpriteAnimationFrameData(
              srcPosition: Vector2(size.x * frame, 0),
              srcSize: size,
              stepTime: stepTime,
            ),
        ],
        loop: false,
      );
}
