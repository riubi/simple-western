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
import 'package:simple_western/effect/blast.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/entity/gun.dart';
import 'package:simple_western/entity/player_animation.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/interface/floating_text.dart';
import 'package:simple_western/object/dynamite.dart';
import 'package:simple_western/scene/darkness.dart';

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

  /// Sticks of dynamite a fighter starts with, and the most it carries.
  static const startSticks = 2;
  static const mostSticks = 3;

  /// Where the hand lets go of a stick: this far ahead of the middle of
  /// the body and down from its top. How far ahead the stick comes down,
  /// and how far up or down the ground when thrown while walking up or
  /// down.
  static const _handReach = 6.0;
  static const _handHeight = 12.0;
  static const throwReach = 150.0;
  static const _throwAside = 50.0;

  /// How far ahead a stick can be thrown at an enemy, and how far up or
  /// down the ground from the thrower's line the enemy may stand.
  static const aimReach = 260.0;
  static const _aimAside = 60.0;

  /// The least room a stick lands from the arena's sides, so it lies in it
  /// after skipping on.
  static const _throwEdge = 12.0;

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

  /// Whether the player carries dynamite: people do, bots don't.
  final bool carriesDynamite;

  /// Sticks of dynamite left, and whether the key to throw one is still
  /// held since it threw the last: a stick a press.
  late int _sticks = carriesDynamite ? startSticks : 0;
  bool _throwHeld = false;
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

  /// Fires when a stick of dynamite leaves the hand, on the owner's screen
  /// only, with where it leaves the hand and where it comes down.
  void Function(Vector2 hand, Vector2 target)? onThrow;

  /// Hit points at full health: as many as a person has, unless given.
  final int _fullHp;

  /// How long since the player last fired: at night its muzzle flash
  /// shows where it is for a moment.
  double sinceShot = double.infinity;

  /// How much of the fighter shows at night: one of the other side fades
  /// out of sight in the dark.
  late final NightFade nightFade =
      NightFade(Rect.fromLTRB(0, 0, size.x, size.y).inflate(drawnRoom));

  /// How far round the fighter its figure, shadow and bars are drawn.
  static const drawnRoom = 64.0;

  /// How far a muzzle flash lights up the night, and for how long.
  static const _muzzleLightReach = 72.0;
  static const _muzzleLightTime = .16;

  /// [animationSet] says what the player looks like, which gun it carries
  /// and for which team. [maxHp] makes it tougher or weaker than a person.
  Player(KeyBindingSet keySet, PlayerAnimationSet animationSet,
      {this.label = '',
      this.isRemote = false,
      int? maxHp,
      this.carriesDynamite = true})
      : gun = Gun(animationSet.weapon),
        team = animationSet.team,
        _fullHp = maxHp ?? _maxHp,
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
  int get maxHp => _fullHp;

  @override
  bool get isExternallyDriven => isRemote;

  /// Whether the computer plays this fighter on its own.
  bool get isBot => false;

  /// Whether someone plays this fighter on this screen.
  bool get isLocalPerson => !isRemote && !isBot;

  @override
  Future<void> onLoad() async {
    decorator.addLast(nightFade);
    await addAll([animation, hitBox]);
    await super.onLoad();
  }

  @override
  void update(double dt) {
    // Holding reload with a full gun doesn't start a reload.
    if (!animation.isReloading) {
      _stopReloadingWhenFull();
    }
    _watchThrowKey();
    sinceShot += dt;

    super.update(dt);
  }

  int get sticks => _sticks;

  /// Gives the player another stick of dynamite, up to [mostSticks], if it
  /// carries any.
  void giveStick() {
    if (carriesDynamite) {
      _sticks = min(mostSticks, _sticks + 1);
    }
  }

  /// Takes the sticks a player has left from its owner's report.
  void syncSticks(int sticks) {
    if (carriesDynamite) {
      _sticks = sticks.clamp(0, mostSticks);
    }
  }

  /// Throws a lit stick of dynamite from [hand] to come down at [target]
  /// on the ground. A remote figure throws one when its owner reports it.
  void throwDynamite(Vector2 hand, Vector2 target) {
    _sticks = max(0, _sticks - 1);
    final drop = size.y - _handHeight;
    _addToArena(Dynamite(
        from: Vector2(hand.x, hand.y + drop), height: drop, to: target));
    onThrow?.call(hand, target);
  }

  /// Throws a stick at each press of the key, when the hands are free.
  void _watchThrowKey() {
    if (isRemote || !currentStates.contains(ObjectState.dynamite)) {
      _throwHeld = false;
      return;
    }
    if (_throwHeld || eliminated || animation.isBlocked) {
      return;
    }

    _throwHeld = true;
    if (_sticks == 0) {
      sayPhrase('No dynamite!');
      return;
    }
    throwDynamite(_pointAhead(_handReach, _handHeight), _throwTarget());
  }

  /// Where a stick thrown now comes down, inside the arena: at an enemy's
  /// feet, if one stands ahead.
  Vector2 _throwTarget() {
    final arena = parent! as PositionComponent;
    return throwTarget(feet, facing,
        states: currentStates,
        arena: arena.size,
        enemies: [
          for (final other in arena.children.query<Player>())
            if (other.team != team && !other.eliminated) other.feet,
        ]);
  }

  /// Where a stick thrown by a fighter standing with its feet at [feet]
  /// and facing [facing] (1 right, -1 left) comes down, inside an [arena]
  /// of that size. It lies, once it skips on, at the feet of the nearest of
  /// [enemies], given by their feet, that stands ahead within [aimReach]
  /// and near the thrower's line, and whose blast wouldn't reach the
  /// thrower. With no such enemy, it comes down [throwReach] ahead, further
  /// up or down the ground while it walks up or down, as [states] say.
  static Vector2 throwTarget(Vector2 feet, double facing,
      {required Set<ObjectState> states,
      required Vector2 arena,
      Iterable<Vector2> enemies = const []}) {
    final thrower = Rect.fromLTWH(feet.x - standingSize.x / 2,
        feet.y - standingSize.y, standingSize.x, standingSize.y);
    Vector2? aim;
    for (final enemy in enemies) {
      final ahead = (enemy.x - feet.x) * facing;
      if (ahead > 0 &&
          ahead <= aimReach &&
          (enemy.y - feet.y).abs() <= _aimAside &&
          !Blast.reaches(thrower, enemy.toOffset()) &&
          (aim == null || feet.distanceTo(enemy) < feet.distanceTo(aim))) {
        aim = enemy;
      }
    }

    var aside = 0.0;
    if (states.contains(ObjectState.up)) aside -= _throwAside;
    if (states.contains(ObjectState.down)) aside += _throwAside;
    final target = aim != null
        ? Vector2(aim.x - facing * Dynamite.skip, aim.y)
        : Vector2(feet.x + facing * throwReach, feet.y + aside);
    return Vector2(
      target.x.clamp(_throwEdge, arena.x - _throwEdge),
      target.y.clamp(standingSize.y, arena.y),
    );
  }

  /// Where the player stands: the middle of the bottom of its body.
  Vector2 get feet => _pointAhead(0, size.y);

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
    sinceShot = 0;
    Darkness.flash(parent, muzzle.toOffset(),
        radius: _muzzleLightReach, time: _muzzleLightTime);
    final groundY = muzzle.y - weapon.muzzle.height + size.y;
    for (final (i, drift) in weapon.pellets.indexed) {
      _addToArena(Bullet(direction,
          shooter: this,
          groundY: groundY,
          distance: weapon.rollDistance(distances),
          drift: drift,
          luck: shot + i)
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
