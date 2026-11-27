import 'dart:math';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/controllable.dart';
import 'package:simple_western/behavioral/damageable.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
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
  static final _bulletOffset = Vector2(32, 8);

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

    final bullet = Bullet(isTurnRight() ? 1 : -1, shooter: this)
      ..position = _bulletSpawnPoint();
    parent?.add(bullet);
  }

  void _reload() {
    if (gun.reload()) {
      game.audio.play(Sound.reload);
    }
  }

  Vector2 _bulletSpawnPoint() {
    final spawnPoint = position + _bulletOffset;
    if (isTurnLeft()) {
      spawnPoint.x -= animation.size.x / 2 + _bulletOffset.x;
    }
    return spawnPoint;
  }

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
