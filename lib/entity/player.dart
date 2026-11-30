import 'dart:math';
import 'dart:ui' show Offset, Rect;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/controllable.dart';
import 'package:simple_western/behavioral/damageable.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/config/weapon.dart';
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

  /// Whether the player said the gun is empty since it last held a round,
  /// so holding the trigger doesn't say it at every click.
  bool _saidNoAmmo = false;
  final Gun gun;
  final String label;

  /// The side the player is on, whose colour it wears.
  final Team team;

  /// Whether another device drives this player in an online game. Its hits
  /// count only there; this screen only shows what the owner reports.
  final bool isRemote;

  /// Fires when a shot leaves the muzzle, on the owner's screen only, with
  /// the [fireShot] seed the other screens fire it with.
  void Function(Vector2 muzzle, double direction, int seed)? onShot;

  /// [animationSet] says what the player looks like, which gun it carries
  /// and for which team.
  Player(KeyBindingSet keySet, PlayerAnimationSet animationSet,
      {this.label = '', this.isRemote = false})
      : gun = Gun(animationSet.weapon),
        team = animationSet.team,
        super(size: standingSize) {
    initControl(_xSpeed, _ySpeed, keySet, () => animation.isBlocked);

    gun.addClipListener(_rearm);

    animation = PlayerAnimation(
      size,
      currentStates,
      animationSet,
      pace: () => pace,
      onShoot: _shoot,
      onReload: _reload,
      onReloaded: _stopReloadingWhenFull,
      onStep: _kickUpDust,
      onFall: _hitTheGround,
    );
  }

  @override
  int get maxHp => _maxHp;

  @override
  bool get isExternallyDriven => isRemote;

  @override
  Future<void> onLoad() async {
    await addAll([animation, hitBox]);
    await super.onLoad();
  }

  @override
  void update(double dt) {
    // Holding reload with a full gun doesn't start a reload.
    if (!animation.isReloading) {
      _stopReloadingWhenFull();
    }

    super.update(dt);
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

  Weapon get weapon => gun.weapon;

  /// The height the player's bullets fly at.
  double get shotHeight => position.y + weapon.muzzle.height;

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
    // A remote figure's bullets come with the owner's shoot messages.
    if (isRemote) {
      return;
    }

    if (!gun.shoot()) {
      game.audio.play(Sound.emptyClip);
      _sayNoAmmo();
      return;
    }

    fireShot(_pointAhead(weapon.muzzle.reach, weapon.muzzle.height), facing);
  }

  /// Fires a shot from [muzzle] in [direction] (1 right, -1 left): the gun's
  /// bullet, or its fan of pellets. The shot's [seed] rolls how far they
  /// fly: the shooter's screen picks it and sends it with the shot, so the
  /// other screens' bullets drop where its own do. Without one, as from a
  /// peer that sends none, any.
  void fireShot(Vector2 muzzle, double direction, {int? seed}) {
    final shot = seed ?? Random().nextInt(1 << 31);
    final distances = Random(shot);

    game.audio.playShot(weapon.shotSounds);

    _addToArena(PixelEffects.muzzleFlash(muzzle, direction,
        priority: priority + 1, heavy: weapon.pellets.length > 1));
    final groundY = muzzle.y - weapon.muzzle.height + size.y;
    for (final drift in weapon.pellets) {
      _addToArena(Bullet(direction,
          shooter: this,
          groundY: groundY,
          distance: weapon.rollDistance(distances),
          drift: drift)
        ..position = Vector2(muzzle.x, muzzle.y - Bullet.thickness / 2));
    }

    onShot?.call(muzzle, direction, shot);
  }

  void _reload() {
    if (gun.reload()) {
      game.audio.play(Sound.reload);
      _addToArena(PixelEffects.casing(
          _pointAhead(weapon.breech.reach, weapon.breech.height), facing,
          color: weapon.casingColor, priority: priority + 1));
    }
  }

  /// Drops the reload a full gun doesn't need: one held with nothing to
  /// load, or one about to go round again once the last round is in. A
  /// remote figure plays its owner's states, which already did.
  void _stopReloadingWhenFull() {
    if (!isRemote && gun.isFull) {
      currentStates.remove(ObjectState.reload);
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

  /// Says so at the first click of the trigger on an empty gun.
  void _sayNoAmmo() {
    if (!_saidNoAmmo) {
      _saidNoAmmo = true;
      sayPhrase('No Ammo!');
    }
  }

  void _rearm(int bullets) {
    if (bullets > 0) {
      _saidNoAmmo = false;
    }
  }

  void _sayEliminatingPhrase() {
    if (_rollChance(_deathPhraseChance)) {
      sayPhrase(_deathPhrases[Random().nextInt(_deathPhrases.length)]);
    }
  }

  bool _rollChance(int percent) => Random().nextInt(100) <= percent;
}
