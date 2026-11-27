import 'package:flame/components.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/config/player_animation_set.dart';

/// What the player's sprite is doing, resolved from the current states.
enum PlayerAction { dying, reloading, shooting, standing, walking }

class PlayerAnimation extends SpriteAnimationComponent
    with HasGameReference, Shadowable {
  static const _bottomPositionOffset = 6;
  static final defaultSize = Vector2.all(70);

  late final SpriteAnimation _standing;
  late final SpriteAnimation _going;
  late final SpriteAnimation _shooting;
  late final SpriteAnimation _reloading;
  late final SpriteAnimation _death;

  final PlayerAnimationSet _set;
  final Set<ObjectState> _states;
  final void Function() _onShoot;
  final void Function() _onReload;

  PlayerAnimation(
    Vector2 parentSize,
    this._states,
    this._set, {
    required void Function() onShoot,
    required void Function() onReload,
  })  : _onShoot = onShoot,
        _onReload = onReload,
        super(size: defaultSize) {
    position
      ..y = _bottomPositionOffset + parentSize.y - size.y
      ..x = parentSize.x / 2 - size.x / 2;

    anchor = Anchor.topLeft;
  }

  /// Whether the player is dead or a shot or reload is still playing.
  bool get isBlocked =>
      _states.contains(ObjectState.dead) ||
      ((animation == _shooting || animation == _reloading) &&
          !(animationTicker?.done() ?? true));

  /// Picks the action to show. Earlier checks win: death over reloading,
  /// reloading over shooting, and so on.
  static PlayerAction actionFor(Set<ObjectState> states,
      {required bool isBusy}) {
    if (states.contains(ObjectState.dead)) {
      return PlayerAction.dying;
    }
    if (states.contains(ObjectState.reload)) {
      return PlayerAction.reloading;
    }
    if (states.contains(ObjectState.shoot)) {
      return PlayerAction.shooting;
    }
    if (isBusy || states.isEmpty) {
      return PlayerAction.standing;
    }
    return PlayerAction.walking;
  }

  @override
  Future<void> onLoad() async {
    _standing = await _loadAnimation(_set.standingData);
    _going = await _loadAnimation(_set.goingData);
    _death = await _loadAnimation(_set.deathData);
    _shooting = await _loadAnimation(_set.shootingData);
    _reloading = await _loadAnimation(_set.reloadData);

    animation = _standing;

    await super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);

    switch (actionFor(_states, isBusy: isBlocked)) {
      case PlayerAction.dying:
        animation = _death;
      case PlayerAction.reloading:
        _playRepeating(_reloading, onStart: _onReload);
      case PlayerAction.shooting:
        _playRepeating(_shooting, onComplete: _onShoot);
      case PlayerAction.standing:
        // After a shot the gun stays raised until the player moves.
        if (animation != _shooting) {
          animation = _standing;
        }
      case PlayerAction.walking:
        animation = _going;
    }
  }

  /// Switches to [next] and keeps looping it from the second frame for as
  /// long as the action lasts.
  void _playRepeating(SpriteAnimation next,
      {void Function()? onStart, void Function()? onComplete}) {
    if (animation != next) {
      animation = next;
      animationTicker
        ?..onStart = onStart
        ..onComplete = onComplete;
    }

    final ticker = animationTicker!;
    if (ticker.done()) {
      ticker
        ..reset()
        ..currentIndex = 1;
    }
  }

  Future<SpriteAnimation> _loadAnimation(
          (String, SpriteAnimationData) spriteData) =>
      game.loadSpriteAnimation(spriteData.$1, spriteData.$2);
}
