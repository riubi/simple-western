import 'dart:math';

import 'package:flame/components.dart';
import 'package:simple_western/interface/tiled_background.dart';
import 'package:simple_western/object/cloud.dart';
import 'package:simple_western/object/vulture.dart';

/// The evening sky over the arena, whose far edge is the horizon at y = 0:
/// the sky itself with its first stars, the setting sun, clouds drifting
/// by, vultures circling and the mesas and the town on the horizon. At
/// night the moon is up instead of the sun, and the vultures are gone.
class Sky extends PositionComponent with HasGameReference {
  /// The sky, the horizon and the sun, under assets/images.
  static const skyAsset = 'backgrounds/sky.png';
  static const _stars = 'backgrounds/stars.png';
  static const horizonAsset = 'backgrounds/horizon.png';
  static const sunAsset = 'objects/sun.png';
  static const _moonAsset = 'objects/moon.png';

  /// Where the moon's middle is at night, from the middle of the horizon:
  /// low enough for wide screens to show it.
  static final moonAt = Vector2(-240, -98);
  static const _cloudKinds = 5;
  static final _clouds = [
    for (var kind = 1; kind <= _cloudKinds; kind++) 'objects/cloud$kind.png',
  ];

  /// How high the stars begin: where the sky turns dark enough.
  static const _starsHeight = 400.0;

  /// How high the sun's middle is: low enough to set behind the mesas.
  static const sunHeight = 44.0;

  static const _cloudMinSpeed = 8.0;
  static const _cloudMaxSpeed = 30.0;

  /// How high the clouds float: over the mesas, and low enough for short
  /// screens to show some.
  static const _cloudLowest = 150.0;
  static const _cloudHighest = 420.0;

  /// Where the first clouds are, as shares of half [_cloudSpread].
  static const _starterCloudPositions = [-.9, -.4, 0.6, 0.9];
  static const _cloudSpread = 1536.0;

  /// What the vultures circle, how wide, and in how many seconds.
  static final _vultureCentre = Vector2(-260, -215);
  static const _vultureCircles = [(36.0, 16.0), (52.0, 21.0), (64.0, 25.0)];
  static const _minGlideTime = 1.2;
  static const _maxGlideTime = 2.0;

  /// The vultures and the mesas are in front of the clouds, which are added
  /// all the time.
  static const _frontPriority = 1;

  final List<Sprite> _cloudSprites = [];
  final Random _random = Random();

  final bool night;

  Sky({this.night = false}) : super(anchor: Anchor.bottomCenter);

  @override
  Future<void> onLoad() async {
    _cloudSprites
        .addAll([for (final cloud in _clouds) await Sprite.load(cloud)]);

    await addAll([
      TiledBackground(skyAsset, TileSpread.upwards),
      TiledBackground(_stars, TileSpread.alongHorizon,
          position: Vector2(0, -_starsHeight)),
      SpriteComponent(
        sprite: await Sprite.load(night ? _moonAsset : sunAsset),
        anchor: Anchor.center,
        position: night ? moonAt : Vector2(0, -sunHeight),
      ),
      for (final share in _starterCloudPositions)
        _createCloud(x: _cloudSpread / 2 * share),
      if (!night)
        for (final (index, (radius, period)) in _vultureCircles.indexed)
          Vulture(
            centre: _vultureCentre,
            radius: radius,
            period: period,
            angle: 2 * pi * index / _vultureCircles.length,
            glideTime: _minGlideTime +
                _random.nextDouble() * (_maxGlideTime - _minGlideTime),
            priority: _frontPriority,
          ),
      TiledBackground(horizonAsset, TileSpread.alongHorizon,
          priority: _frontPriority),
    ]);

    await super.onLoad();
  }

  @override
  void onChildrenChanged(Component child, ChildrenChangeType type) {
    // Only a cloud that left needs replacing; the rest of the sky stays.
    if (type == ChildrenChangeType.removed && child is Cloud) {
      add(_createCloud());
    }

    super.onChildrenChanged(child, type);
  }

  /// Half the width of the screen in local units: the sky's middle is in the
  /// middle of the screen.
  double get _visibleHalfWidth {
    final localScale = absoluteScale.x;
    return localScale > 0 ? game.size.x / localScale / 2 : 0;
  }

  Cloud _createCloud({double? x}) {
    final speed = _cloudMinSpeed +
        _random.nextDouble() * (_cloudMaxSpeed - _cloudMinSpeed);
    final sprite = _cloudSprites[_random.nextInt(_cloudSprites.length)];

    // New clouds come in from just past the left edge of the screen.
    final start =
        x ?? -max(_cloudSpread / 2, _visibleHalfWidth) - sprite.srcSize.x;
    final height =
        _cloudLowest + _random.nextDouble() * (_cloudHighest - _cloudLowest);

    return Cloud(speed, sprite, Vector2(start, -height));
  }
}
