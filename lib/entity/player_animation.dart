import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/config/player_animation_set.dart';

/// What the player's sprite is doing, resolved from the current states.
enum PlayerAction { dying, reloading, shooting, standing, walking }

class PlayerAnimation extends SpriteAnimationComponent
    with HasGameReference, Shadowable {
  static const _bottomPositionOffset = 6;

  /// Two units for each of the 32 art pixels, like the scenery's.
  static final defaultSize = Vector2.all(64);

  late final SpriteAnimation _standing;
  late final SpriteAnimation _going;
  late final SpriteAnimation _shooting;
  late final SpriteAnimation _reloading;
  late final SpriteAnimation _death;

  /// Running plays faster or slower with the pace, within these, so the
  /// feet keep up with the ground without the legs blurring.
  static const _minRunRate = .6;
  static const _maxRunRate = 1.25;

  final PlayerAnimationSet _set;
  final Set<ObjectState> _states;
  final double Function() _pace;
  final void Function() _onShoot;
  final void Function() _onReload;
  final void Function() _onStep;
  final void Function() _onFall;

  PlayerAnimation(
    Vector2 parentSize,
    this._states,
    this._set, {
    required double Function() pace,
    required void Function() onShoot,
    required void Function() onReload,
    required void Function() onStep,
    required void Function() onFall,
  })  : _pace = pace,
        _onShoot = onShoot,
        _onReload = onReload,
        _onStep = onStep,
        _onFall = onFall,
        super(size: defaultSize) {
    position
      ..y = _bottomPositionOffset + parentSize.y - size.y
      ..x = parentSize.x / 2 - size.x / 2;

    anchor = Anchor.topLeft;
  }

  @override
  ({Sprite sprite, Vector2 position, Vector2 size})? get shadowCaster {
    final ticker = animationTicker;
    return ticker == null
        ? null
        : (sprite: ticker.getSprite(), position: Vector2.zero(), size: size);
  }

  /// Whether the player is dead or a shot or reload is still playing.
  bool get isBlocked =>
      _states.contains(ObjectState.dead) ||
      ((animation == _shooting || animation == _reloading) &&
          !(animationTicker?.done() ?? true));

  /// Picks the action to show. Earlier checks win: death over reloading,
  /// reloading over shooting, and so on. A player pushing against a wall or
  /// cover doesn't run on the spot: [isMoving] is whether it got anywhere.
  static PlayerAction actionFor(Set<ObjectState> states,
      {required bool isBusy, required bool isMoving}) {
    if (states.contains(ObjectState.dead)) {
      return PlayerAction.dying;
    }
    if (states.contains(ObjectState.reload)) {
      return PlayerAction.reloading;
    }
    if (states.contains(ObjectState.shoot)) {
      return PlayerAction.shooting;
    }
    if (isBusy || states.isEmpty || !isMoving) {
      return PlayerAction.standing;
    }
    return PlayerAction.walking;
  }

  /// Bakes the shadows of all of [set]'s animations ahead, so a fighter's
  /// first steps, or a fighter coming in mid-fight, don't hold up frames
  /// baking them.
  static Future<void> prepareShadows(
      Images images, PlayerAnimationSet set) async {
    for (final (asset, _) in set.all) {
      Shadowable.prepare(
          await images.load(asset), PlayerAnimationSet.size, defaultSize);
    }
  }

  @override
  Future<void> onLoad() async {
    _standing = await _loadAnimation(_set.standingData);
    _going = await _loadAnimation(_set.goingData);
    _death = await _loadAnimation(_set.deathData);
    _shooting = await _loadAnimation(_set.shootingData);
    _reloading = await _loadAnimation(_set.reloadData);

    await prepareShadows(game.images, _set);

    animation = _standing;

    await super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(animation == _going ? dt * _runRate : dt);

    switch (actionFor(_states, isBusy: isBlocked, isMoving: _pace() > 0)) {
      case PlayerAction.dying:
        _switchTo(_death, onFrame: _fallOn);
      case PlayerAction.reloading:
        _playRepeating(_reloading, onStart: _onReload);
      case PlayerAction.shooting:
        _playRepeating(_shooting, onFrame: _shootOn);
      case PlayerAction.standing:
        // After a shot the gun stays raised until the player moves.
        if (animation != _shooting) {
          _switchTo(_standing);
        }
      case PlayerAction.walking:
        _switchTo(_going, onFrame: _stepOn);
    }
  }

  double get _runRate => _pace().clamp(_minRunRate, _maxRunRate);

  /// Switches to [next] unless it already plays. A new animation starts with
  /// a new ticker, so the callbacks are set on every switch.
  void _switchTo(SpriteAnimation next,
      {void Function()? onStart, void Function(int frame)? onFrame}) {
    if (animation == next) {
      return;
    }

    animation = next;
    animationTicker
      ?..onStart = onStart
      ..onFrame = onFrame;
  }

  /// Switches to [next] and keeps looping it from the second frame for as
  /// long as the action lasts.
  void _playRepeating(SpriteAnimation next,
      {void Function()? onStart, void Function(int frame)? onFrame}) {
    _switchTo(next, onStart: onStart, onFrame: onFrame);

    final ticker = animationTicker!;
    if (ticker.done()) {
      ticker
        ..reset()
        ..currentIndex = 1;
    }
  }

  void _shootOn(int frame) {
    if (frame == PlayerAnimationSet.shotFrame) {
      _onShoot();
    }
  }

  void _stepOn(int frame) {
    if (PlayerAnimationSet.stepFrames.contains(frame)) {
      _onStep();
    }
  }

  void _fallOn(int frame) {
    if (frame == PlayerAnimationSet.fallFrame) {
      _onFall();
    }
  }

  Future<SpriteAnimation> _loadAnimation(
          (String, SpriteAnimationData) spriteData) =>
      game.loadSpriteAnimation(spriteData.$1, spriteData.$2);
}
