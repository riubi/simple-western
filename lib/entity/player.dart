import 'dart:math';
import 'dart:ui' show Offset, Rect;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/controllable.dart';
import 'package:simple_western/behavioral/damageable.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/entity/gun.dart';
import 'package:simple_western/entity/player_animation.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/interface/floating_text.dart';

class Player extends PositionComponent
    with
        Controllable,
        Obstaclable,
        Prioritized,
        Damageable,
        HasVisibility,
        HasGameReference<GameApp> {
  static const _xSpeed = 180;
  static const _ySpeed = 120;
  static const _maxHp = 6;
  static const _deathPhraseChance = 40;

  /// The player's footprint on the ground.
  static final standingSize = Vector2(21, 27);

  /// Where the aimed gun's muzzle and, during a reload, the open cylinder
  /// are drawn, from the middle of the body and from its top.
  static const _muzzleReach = 24.0;
  static const _muzzleHeight = 12.0;
  static const _cylinderReach = 15.0;
  static const _cylinderHeight = 11.0;

  /// Where the figure is drawn, from the top-left, standing with the hat and
  /// lying dead behind where it stood, when facing right.
  static const _standingBody = Rect.fromLTRB(0, -5, 21, 27);
  static const _lyingBody = Rect.fromLTRB(-19.5, 17, 24.5, 27);

  /// How far behind the middle the fallen body lies.
  static const _lyingReach = -9.0;

  static const _flashTime = .05;
  static const _flashFadeTime = .08;
  static const _flinchDistance = 2.0;
  static const _flinchTime = .05;
  static const _flinchReturnTime = .1;

  static const _helloPhrases = [
    "Let's see who's faster!",
    'Fastest gun win!',
    "Ain't my first rodeo..",
    "Let's dance, cowboy!",
    'Hope your mama\nkissed you goodbye!',
    "You'll eat dust!",
  ];

  static const _deathPhrases = [
    'Tell my horse...\nI love her...',
    'Tell my cow...\nI’m not coming home...',
    "I ain't dead...\nyet...",
    'That was a..',
    'Cheap shot!',
    'I’ll be back...\nin another game!',
    'Even legends fall...',
    'Somebody avenge me!',
  ];

  @override
  late final PlayerAnimation animation;

  late final RectangleHitbox hitBox = RectangleHitbox(isSolid: true);

  /// Whether the body of the fallen player lies on the ground yet.
  bool _isDown = false;
  final Gun gun = Gun();
  final String label;

  /// Whether another device drives this player in an online game. Its hits
  /// count only there; its owner reports its hit points, its place and its
  /// bullets, and this screen only shows them.
  final bool isRemote;

  /// Fires when a bullet leaves the muzzle, on the owner's screen only:
  /// online, the reporter turns it into a shoot message.
  void Function(Vector2 muzzle, double direction)? onShot;

  Player(KeyBindingSet keySet, PlayerAnimationSet animationSet,
      {this.label = '', this.isRemote = false})
      : super(size: standingSize) {
    initControl(_xSpeed, _ySpeed, keySet, () => animation.isBlocked);

    gun.addClipListener(_sayWhenNoAmmo);

    animation = PlayerAnimation(
      size,
      currentStates,
      animationSet,
      pace: () => pace,
      onShoot: _shoot,
      onReload: _reload,
      onStep: _kickUpDust,
      onFall: _hitTheGround,
    );
  }

  static Player createFirst() =>
      Player(KeyBindingSet.wasd(), PlayerAnimationSet.of(Fighter.drifter),
          label: '1');

  static Player createSecond() =>
      Player(KeyBindingSet.arrows(), PlayerAnimationSet.of(Fighter.outlaw),
          label: '2');

  @override
  int get maxHp => _maxHp;

  /// A remote player's place interpolates between its owner's snapshots
  /// instead of walking from the states they hold.
  @override
  bool get isExternallyDriven => isRemote;

  @override
  Future<void> onLoad() async {
    await addAll([animation, hitBox]);
    await super.onLoad();
  }

  @override
  void onEliminating() {
    super.onEliminating();

    game.audio.play(Sound.death);

    _sayEliminatingPhrase();
    hitBox.size.y /= 2;
    hitBox.position.y += hitBox.size.y;

    dead();
  }

  /// 1 when facing right, -1 when facing left.
  double get facing => isTurnRight() ? 1 : -1;

  /// The height the player's bullets fly at.
  double get shotHeight => position.y + _muzzleHeight;

  /// What bullets hit: the figure as it is drawn, standing or, once the
  /// body is down, lying, so a bullet that is seen crossing it hits it. The
  /// hitbox only keeps others from walking through.
  Rect get body {
    final drawn = _isDown ? _lyingBody : _standingBody;
    final mirrored = facing > 0
        ? drawn
        : Rect.fromLTRB(
            size.x - drawn.right, drawn.top, size.x - drawn.left, drawn.bottom);
    final topLeft = positionOfAnchor(Anchor.topLeft);
    return mirrored.shift(Offset(topLeft.x, topLeft.y));
  }

  /// Shows a hit by a bullet flying in [direction] (1 right, -1 left): the
  /// sprite flashes and is pushed back a little. Both effects end where they
  /// started, so hits that overlap add up and still leave the sprite in place.
  void flinch(double direction) {
    animation
      ..add(ColorEffect(
        Colors.white,
        EffectController(duration: _flashTime, reverseDuration: _flashFadeTime),
        opacityTo: .85,
      ))
      ..add(MoveByEffect(
        Vector2(direction * _flinchDistance, 0),
        EffectController(
            duration: _flinchTime, reverseDuration: _flinchReturnTime),
      ));
  }

  void sayPhrase(String phrase) =>
      add(FloatingText(phrase, Vector2(size.x / 2, -10)));

  void sayHello() =>
      sayPhrase(_helloPhrases[Random().nextInt(_helloPhrases.length)]);

  void _shoot() {
    // A remote figure's bullets come with the owner's shoot messages; its
    // animation still plays, so all that happens here is visual.
    if (isRemote) {
      return;
    }

    if (!gun.shoot()) {
      game.audio.play(Sound.emptyClip);
      return;
    }

    fireBullet(_pointAhead(_muzzleReach, _muzzleHeight), facing);
  }

  /// Fires a bullet from [muzzle] in [direction] (1 right, -1 left): the
  /// shooting animation calls it on the owner's screen, the owner's shoot
  /// message on every other.
  void fireBullet(Vector2 muzzle, double direction) {
    game.audio.playShot();

    _addToArena(
        PixelEffects.muzzleFlash(muzzle, direction, priority: priority + 1));
    _addToArena(Bullet(direction,
        shooter: this, groundY: muzzle.y - _muzzleHeight + size.y)
      ..position = Vector2(muzzle.x, muzzle.y - Bullet.thickness / 2)
      ..priority = priority + 1);

    onShot?.call(muzzle, direction);
  }

  void _reload() {
    if (gun.reload()) {
      game.audio.play(Sound.reload);
      _addToArena(PixelEffects.casing(
          _pointAhead(_cylinderReach, _cylinderHeight), facing,
          priority: priority + 1));
    }
  }

  void _kickUpDust() => _addToArena(PixelEffects.dust(
        _pointAhead(-3, size.y),
        priority: priority - 1,
      ));

  void _hitTheGround() {
    _isDown = true;
    _addToArena(PixelEffects.dust(
      _pointAhead(_lyingReach, size.y),
      priority: priority + 1,
      count: 8,
      spread: 14,
    ));
  }

  /// A point [reach] ahead of the middle of the body, in the direction the
  /// player faces, and [height] below its top.
  Vector2 _pointAhead(double reach, double height) =>
      position + Vector2(size.x / 2 + reach * facing, height);

  /// Effects and bullets go to the arena, so they don't follow the player.
  void _addToArena(Component component) => parent?.add(component);

  void _sayWhenNoAmmo(int bullets) {
    if (bullets == 0) {
      sayPhrase('No Ammo!');
    }
  }

  void _sayEliminatingPhrase() {
    if (_rollChance(_deathPhraseChance)) {
      sayPhrase(_deathPhrases[Random().nextInt(_deathPhrases.length)]);
    }
  }

  bool _rollChance(int percent) => Random().nextInt(100) <= percent;
}
