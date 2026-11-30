import 'dart:ui';

import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/config/player_animation_set.dart';

/// What the player's sprite is doing, resolved from the current states.
enum PlayerAction { dying, reloading, shooting, standing, walking }

/// The fighter, with its gun drawn over it frame for frame.
class PlayerAnimation extends SpriteAnimationComponent
    with HasGameReference, Shadowable {
  static const _bottomPositionOffset = 6;

  /// Two units for each of the 32 art pixels, like the scenery's.
  static final defaultSize = Vector2.all(64);

  static final _origin = Vector2.zero();

  late final SpriteAnimation _standing;
  late final SpriteAnimation _going;
  late final SpriteAnimation _shooting;
  late final SpriteAnimation _reloading;
  late final SpriteAnimation _death;

  /// The gun's animation for each of the fighter's that shows it. The gun's
  /// frames follow the fighter's ticker, so the two never drift apart, even
  /// as a shot or a reload repeats from its second frame.
  final Map<SpriteAnimation, SpriteAnimation> _guns = {};

  /// Running plays faster or slower with the pace, within these, so the
  /// feet keep up with the ground without the legs blurring.
  static const _minRunRate = .6;
  static const _maxRunRate = 1.25;

  final PlayerAnimationSet _set;
  final Set<ObjectState> _states;
  final double Function() _pace;
  final void Function() _onShoot;
  final void Function() _onReload;
  final void Function() _onReloaded;
  final void Function() _onStep;
  final void Function() _onFall;

  PlayerAnimation(
    Vector2 parentSize,
    this._states,
    this._set, {
    required double Function() pace,
    required void Function() onShoot,
    required void Function() onReload,
    required void Function() onReloaded,
    required void Function() onStep,
    required void Function() onFall,
  })  : _pace = pace,
        _onShoot = onShoot,
        _onReload = onReload,
        _onReloaded = onReloaded,
        _onStep = onStep,
        _onFall = onFall,
        super(size: defaultSize) {
    position
      ..y = _bottomPositionOffset + parentSize.y - size.y
      ..x = parentSize.x / 2 - size.x / 2;

    anchor = Anchor.topLeft;
  }

  @override
  ShadowCaster? get shadowCaster {
    final ticker = animationTicker;
    return ticker == null
        ? null
        : (
            sprite: ticker.getSprite(),
            over: _gunSprite?.image,
            position: _origin,
            size: size
          );
  }

  /// The gun's frame for the fighter's current one.
  Sprite? get _gunSprite {
    final gun = _guns[animation];
    final ticker = animationTicker;
    return gun == null || ticker == null
        ? null
        : gun.frames[ticker.currentIndex].sprite;
  }

  /// Whether the player is dead or a shot or reload is still playing.
  bool get isBlocked =>
      _states.contains(ObjectState.dead) ||
      (_isPlaying && (animation == _shooting || animation == _reloading));

  /// Whether a round of the reload is still going in.
  bool get isReloading => _isPlaying && animation == _reloading;

  /// Whether the animation hasn't ended, as a looping one never does.
  /// Nothing plays before the sheets are loaded, so this is safe to ask
  /// first.
  bool get _isPlaying => !(animationTicker?.done() ?? true);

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

  /// Bakes the shadows of all of [set]'s animations, the gun's in with the
  /// fighter's, ahead, so a fighter's first steps or shot, or a fighter
  /// coming in mid-fight, don't hold up frames baking them.
  static Future<void> prepareShadows(
      Images images, PlayerAnimationSet set) async {
    for (final (:fighter, :gun, data: _) in set.all) {
      Shadowable.prepare(
          await images.load(fighter), PlayerAnimationSet.size, defaultSize,
          over: gun == null ? null : await images.load(gun));
    }
  }

  @override
  Future<void> onLoad() async {
    _standing = await _loadAnimation(_set.standing);
    _going = await _loadAnimation(_set.going);
    _death = await _loadAnimation(_set.death);
    _shooting = await _loadAnimation(_set.shooting);
    _reloading = await _loadAnimation(_set.reload);

    await prepareShadows(game.images, _set);

    animation = _standing;

    await super.onLoad();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // In the fighter's paint, so it flashes with it when hit.
    _gunSprite?.render(canvas, size: size, overridePaint: paint);
  }

  @override
  void update(double dt) {
    super.update(animation == _going ? dt * _runRate : dt);

    switch (actionFor(_states, isBusy: isBlocked, isMoving: _pace() > 0)) {
      case PlayerAction.dying:
        _switchTo(_death, onFrame: _fallOn);
      case PlayerAction.reloading:
        // A round goes in at the start of each go round and has gone in by
        // the end, when the player may have no more to load.
        _playRepeating(_reloading, onStart: _onReload, onComplete: _onReloaded);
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
      {void Function()? onStart,
      void Function(int frame)? onFrame,
      void Function()? onComplete}) {
    if (animation == next) {
      return;
    }

    animation = next;
    animationTicker
      ?..onStart = onStart
      ..onFrame = onFrame
      ..onComplete = onComplete;
  }

  /// Switches to [next] and keeps looping it from the second frame for as
  /// long as the action lasts.
  void _playRepeating(SpriteAnimation next,
      {void Function()? onStart,
      void Function(int frame)? onFrame,
      void Function()? onComplete}) {
    _switchTo(next, onStart: onStart, onFrame: onFrame, onComplete: onComplete);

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

  /// Loads the fighter's animation, and the gun's over it if it shows one.
  Future<SpriteAnimation> _loadAnimation(AnimationSheets sheets) async {
    final fighter = await game.loadSpriteAnimation(sheets.fighter, sheets.data);
    final gun = sheets.gun;
    if (gun != null) {
      _guns[fighter] = await game.loadSpriteAnimation(gun, sheets.data);
    }
    return fighter;
  }
}
