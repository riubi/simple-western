import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/particles.dart';

/// Short effects made of square pixels, so they need no sprites and match
/// the pixel art: muzzle flashes, gun smoke, dust, hits and spent casings.
///
/// Each factory returns a component to add to the arena at `at`. Its
/// `priority` places it in the arena's depth order, like the players.
abstract final class PixelEffects {
  static final _random = Random();

  static const _flashCore = Color(0xFFFFF6C8);
  static const _flashSparks = [Color(0xFFFFD25A), Color(0xFFFF9A2E)];
  static const _smoke = Color(0xFFE6DCCB);
  static const _dust = Color(0xFFF6D48C);
  static const _darkDust = Color(0xFFC28E32);
  static const _blood = Color(0xFF9E2B25);

  /// A flash and a puff of smoke at the muzzle of a gun pointing in
  /// [direction] (1 right, -1 left). A [heavy] load, such as a shotgun's,
  /// flashes bigger and throws out twice the sparks and smoke.
  static Component muzzleFlash(Vector2 at, double direction,
      {required int priority, bool heavy = false}) {
    final load = heavy ? 2 : 1;
    return _burst(at, priority, [
      _pixel(_flashCore, size: heavy ? 4 : 3, lifespan: .06, fade: false),
      for (var i = 0; i < 3 * load; i++)
        _pixel(
          _flashSparks[i % _flashSparks.length],
          lifespan: _between(.06, .12),
          speed: Vector2(direction * _between(60, 140), _between(-35, 35)),
        ),
      for (var i = 0; i < 5 * load; i++)
        _pixel(
          _smoke,
          size: i.isEven ? 3 : 2,
          lifespan: _between(.4, .7),
          speed: Vector2(direction * _between(10, 35), _between(-14, -4)),
          acceleration: Vector2(-direction * 25, -6),
        ),
    ]);
  }

  /// Dust kicked up from the ground, such as by a step or a fall.
  static Component dust(Vector2 at,
          {required int priority, int count = 2, double spread = 3}) =>
      _burst(at, priority, [
        for (var i = 0; i < count; i++)
          _pixel(
            i.isEven ? _dust : _darkDust,
            size: 2,
            lifespan: _between(.25, .45),
            position: Vector2(_between(-spread, spread), 0),
            speed: Vector2(_between(-14, 14), _between(-16, -5)),
            acceleration: Vector2(0, 22),
          ),
      ]);

  /// Bits knocked back towards the shooter when a bullet flying in
  /// [direction] hits something of [color], or the ground's colour.
  static Component impact(Vector2 at, double direction,
          {required int priority, Color? color}) =>
      _burst(at, priority, [
        for (var i = 0; i < 6; i++)
          _pixel(
            i < 4 ? color ?? _darkDust : _dust,
            size: i.isEven ? 2 : 1,
            lifespan: _between(.2, .38),
            speed: Vector2(-direction * _between(15, 60), _between(-50, 10)),
            acceleration: Vector2(0, 160),
          ),
      ]);

  /// Pieces of a prop [width] wide and of [color] breaking apart around
  /// [at]: flung up, falling back and fading, in a puff of dust.
  static Component debris(Vector2 at, Color color,
          {required double width, required int priority}) =>
      _burst(at, priority, [
        for (var i = 0; i < 14; i++)
          _pixel(
            i % 3 == 0 ? _shaded(color) : color,
            size: i.isEven ? 3 : 2,
            lifespan: _between(.35, .6),
            position: Vector2(_between(-width / 2, width / 2), _between(-6, 6)),
            speed: Vector2(_between(-70, 70), _between(-110, -30)),
            acceleration: Vector2(0, 260),
          ),
        for (var i = 0; i < 8; i++)
          _pixel(
            i.isEven ? _dust : _smoke,
            size: 3,
            lifespan: _between(.4, .7),
            position: Vector2(_between(-width / 2, width / 2), _between(0, 8)),
            speed: Vector2(_between(-25, 25), _between(-20, -6)),
            acceleration: Vector2(0, 10),
          ),
      ]);

  /// A hit on a player.
  static Component bloodHit(Vector2 at, double direction,
          {required int priority}) =>
      impact(at, direction, color: _blood, priority: priority);

  /// A spent casing, or shotgun shell, of [color] dropped while reloading a
  /// gun held by someone facing [facing] (1 right, -1 left).
  static Component casing(Vector2 at, double facing,
          {required Color color, required int priority}) =>
      _burst(at, priority, [
        _pixel(
          color,
          size: 2,
          lifespan: .45,
          speed: Vector2(-facing * _between(10, 25), -40),
          acceleration: Vector2(0, 320),
        ),
      ]);

  static Component _burst(Vector2 at, int priority, List<Particle> pixels) =>
      ParticleSystemComponent(
        position: at,
        priority: priority,
        particle: ComposedParticle(
          children: pixels,
          lifespan: pixels.map((pixel) => pixel.lifespan).reduce(max),
          applyLifespanToChildren: false,
        ),
      );

  /// One square pixel that moves and fades out over its [lifespan].
  static Particle _pixel(
    Color color, {
    required double lifespan,
    double size = 1,
    bool fade = true,
    Vector2? position,
    Vector2? speed,
    Vector2? acceleration,
  }) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = false;
    final rect = Rect.fromLTWH(-size / 2, -size / 2, size, size);

    return AcceleratedParticle(
      lifespan: lifespan,
      position: position,
      speed: speed,
      acceleration: acceleration,
      child: ComputedParticle(
        renderer: (canvas, particle) {
          if (fade) {
            paint.color = color.withValues(alpha: 1 - particle.progress);
          }
          canvas.drawRect(rect, paint);
        },
      ),
    );
  }

  /// [color] in shadow, for the far sides of pieces.
  static Color _shaded(Color color) =>
      Color.lerp(color, const Color(0xFF000000), .4)!;

  static double _between(double from, double to) =>
      from + _random.nextDouble() * (to - from);
}
