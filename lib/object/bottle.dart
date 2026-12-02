import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/pierceable.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/scenery.dart';

/// What stands on a saloon's tables and shelves.
enum Glassware {
  whiskey('objects/bottle.png', Color(0xFFC07A2A), width: 3),
  gin('objects/bottle-green.png', Color(0xFFD6E6E0), width: 3),
  shot('objects/shot-glass.png', Color(0xFFD9923A), width: 2);

  const Glassware(this.asset, this.drink, {required this.width});

  final String asset;

  /// What is in it, which splashes as it breaks.
  final Color drink;

  /// How wide it is, in its art's pixels.
  final int width;
}

/// A bottle or a glass standing on a table or a shelf. Bullets fly through
/// it and break it: the glass flies, what was in it splashes on, and it is
/// gone.
class Bottle extends SpriteComponent
    with Pierceable, HasGameReference<GameApp> {
  /// Each pixel of the art of what stands on, and of the bottles, is this
  /// many of the arena's units.
  static const artPixel = 2.0;

  /// How loud each one breaks: several may go at once.
  static const _volume = .4;

  final Glassware kind;

  /// What it stands on: it is drawn just in front of it, and fades with it
  /// when that turns see-through over a player behind it.
  final Scenery standsOn;

  bool _broken = false;

  /// A bottle of [kind] on [standsOn], its bottom-left corner at
  /// [bottomLeft] in the arena.
  Bottle(this.kind, {required Vector2 bottomLeft, required this.standsOn})
      : super(position: bottomLeft, anchor: Anchor.bottomLeft);

  /// Bottles and glasses stood about [holder], already drawn, at the
  /// [spots] on its image: for each, the art pixel the left of a bottle
  /// stands at and the row under it, from the image's top. Which stands
  /// where, and which spots stay empty, [holder]'s place picks, so every
  /// screen sets out the same.
  static List<Bottle> setOut(Scenery holder, List<(int x, int row)> spots,
      {double filled = .8}) {
    final drawn = holder.spriteComponent;
    if (drawn == null) {
      return [];
    }
    final random = Random(
        holder.position.x.round() * 7919 + holder.position.y.round() * 31);
    final image = holder.position + drawn.position;
    return [
      for (final (x, row) in spots)
        if (random.nextDouble() < filled)
          Bottle(
            Glassware.values[random.nextInt(Glassware.values.length)],
            bottomLeft: image + Vector2(x * artPixel, row * artPixel),
            standsOn: holder,
          ),
    ];
  }

  bool get isBroken => _broken;

  @override
  Future<void> onLoad() async {
    sprite = await Sprite.load(kind.asset);
    size = sprite!.originalSize / 2;
    priority = standsOn.priority + 1;
    await super.onLoad();
  }

  @override
  Rect? get pierceZone => _broken ? null : toRect();

  /// Breaks it, struck by a bullet flying in [direction].
  @override
  void pierce(double direction) {
    if (_broken) {
      return;
    }
    _broken = true;
    game.audio.play(Sound.glass, volume: _volume);
    final at = toRect().center;
    final middle = Vector2(at.dx, at.dy);
    parent
      ?..add(PixelEffects.glass(middle, direction, priority: priority + 1))
      ..add(PixelEffects.spill(middle, direction,
          color: kind.drink, priority: priority + 1));
    removeFromParent();
  }

  @override
  void update(double dt) {
    super.update(dt);

    priority = standsOn.priority + 1;
    opacity = standsOn.spriteComponent?.opacity ?? 1;
  }
}
