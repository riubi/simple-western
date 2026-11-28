import 'dart:math';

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
        CollisionCallbacks,
        HasGameReference<GameApp> {
  static const _xSpeed = 180;
  static const _ySpeed = 120;
  static const _maxHp = 6;
  static const _deathPhraseChance = 40;
  static final _defaultSize = Vector2(21, 27);

  /// Where the drawn gun's muzzle and the hand holding it during a reload
  /// are, from the middle of the body and from its top.
  static const _muzzleReach = 19.0;
  static const _muzzleHeight = 11.5;
  static const _handReach = 8.0;
  static const _handHeight = 11.0;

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
  final Gun gun = Gun();
  final String label;

  Player(KeyBindingSet keySet, PlayerAnimationSet animationSet,
      {this.label = ''})
      : super(size: _defaultSize) {
    initControl(_xSpeed, _ySpeed, keySet, () => animation.isBlocked);

    gun.addClipListener(_sayWhenNoAmmo);

    animation = PlayerAnimation(
      size,
      currentStates,
      animationSet,
      onShoot: _shoot,
      onReload: _reload,
      onStep: _kickUpDust,
      onFall: _hitTheGround,
    );
  }

  static Player createFirst() =>
      Player(KeyBindingSet.wasd(), PlayerAnimationSet.firstSkin(), label: '1');

  static Player createSecond() =>
      Player(KeyBindingSet.arrows(), PlayerAnimationSet.secondSkin(),
          label: '2');

  @override
  int get maxHp => _maxHp;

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
    if (!gun.shoot()) {
      game.audio.play(Sound.emptyClip);
      return;
    }

    game.audio.playShot();

    final muzzle = _pointAhead(_muzzleReach, _muzzleHeight);
    _addToArena(
        PixelEffects.muzzleFlash(muzzle, facing, priority: priority + 1));
    _addToArena(Bullet(facing, shooter: this)
      ..position = Vector2(muzzle.x, muzzle.y - Bullet.thickness / 2)
      ..priority = priority + 1);
  }

  void _reload() {
    if (gun.reload()) {
      game.audio.play(Sound.reload);
      _addToArena(PixelEffects.casing(
          _pointAhead(_handReach, _handHeight), facing,
          priority: priority + 1));
    }
  }

  void _kickUpDust() => _addToArena(PixelEffects.dust(
        _pointAhead(-3, size.y),
        priority: priority - 1,
      ));

  void _hitTheGround() => _addToArena(PixelEffects.dust(
        _pointAhead(0, size.y),
        priority: priority + 1,
        count: 8,
        spread: 14,
      ));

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
