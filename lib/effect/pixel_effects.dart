import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/particles.dart';
import 'package:simple_western/behavioral/between.dart';

/// Short effects made of square pixels, so they need no sprites and match
/// the pixel art: muzzle flashes, gun smoke, dust, hits, spent casings,
/// blasts and blown sand.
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
  static const _fire = [
    Color(0xFFFFE07A),
    Color(0xFFFFA634),
    Color(0xFFE5532A),
    Color(0xFFB12A1E),
  ];
  static const _soot = Color(0xFF3A2E26);
  static const _ash = Color(0xFF6E625A);
  static const _heat = Color(0xFFFFE9B0);
  static const _sand = Color(0xFFFBE3AE);
  static const _glassShard = Color(0xFFD8ECF0);

  /// Ground seen from above at a slant: what flies out across it covers
  /// less height than width.
  static const _groundSlant = .6;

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
          lifespan: _random.between(.06, .12),
          speed: Vector2(
              direction * _random.between(60, 140), _random.between(-35, 35)),
        ),
      for (var i = 0; i < 5 * load; i++)
        _pixel(
          _smoke,
          size: i.isEven ? 3 : 2,
          lifespan: _random.between(.4, .7),
          speed: Vector2(
              direction * _random.between(10, 35), _random.between(-14, -4)),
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
            lifespan: _random.between(.25, .45),
            position: Vector2(_random.between(-spread, spread), 0),
            speed: Vector2(_random.between(-14, 14), _random.between(-16, -5)),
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
            lifespan: _random.between(.2, .38),
            speed: Vector2(
                -direction * _random.between(15, 60), _random.between(-50, 10)),
            acceleration: Vector2(0, 160),
          ),
      ]);

  /// Sparks struck off stone or iron by a bullet flying in [direction]:
  /// flung back and up, falling as they fade.
  static Component sparks(Vector2 at, double direction,
          {required int priority}) =>
      _burst(at, priority, [
        _pixel(_flashCore, size: 2, lifespan: .05, fade: false),
        for (var i = 0; i < 6; i++)
          _pixel(
            _flashSparks[i % _flashSparks.length],
            lifespan: _random.between(.1, .25),
            speed: Vector2(-direction * _random.between(30, 110),
                _random.between(-90, 20)),
            acceleration: Vector2(0, 260),
          ),
      ]);

  /// A lamp's glass broken by a bullet flying in [direction]: a flash, and
  /// shards glinting as they fall.
  static Component glass(Vector2 at, double direction,
          {required int priority}) =>
      _burst(at, priority, [
        _pixel(_flashCore, size: 3, lifespan: .06, fade: false),
        for (var i = 0; i < 8; i++)
          _pixel(
            i.isEven ? _glassShard : _flashSparks[0],
            lifespan: _random.between(.25, .45),
            speed: Vector2(
                direction * _random.between(-30, 60), _random.between(-60, 10)),
            acceleration: Vector2(0, 280),
          ),
      ]);

  /// What was in a bottle a bullet flying in [direction] broke, of [color]:
  /// splashed on along the bullet's way and dripping down.
  static Component spill(Vector2 at, double direction,
          {required Color color, required int priority}) =>
      _burst(at, priority, [
        for (var i = 0; i < 7; i++)
          _pixel(
            color,
            size: i < 3 ? 2 : 1,
            lifespan: _random.between(.25, .5),
            speed: Vector2(
                direction * _random.between(10, 70), _random.between(-45, 5)),
            acceleration: Vector2(0, 300),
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
            lifespan: _random.between(.35, .6),
            position: Vector2(
                _random.between(-width / 2, width / 2), _random.between(-6, 6)),
            speed:
                Vector2(_random.between(-70, 70), _random.between(-110, -30)),
            acceleration: Vector2(0, 260),
          ),
        for (var i = 0; i < 8; i++)
          _pixel(
            i.isEven ? _dust : _smoke,
            size: 3,
            lifespan: _random.between(.4, .7),
            position: Vector2(
                _random.between(-width / 2, width / 2), _random.between(0, 8)),
            speed: Vector2(_random.between(-25, 25), _random.between(-20, -6)),
            acceleration: Vector2(0, 10),
          ),
      ]);

  /// A powder blast around [at]: a white-hot flash over a fireball, the
  /// ground lit up and a ring of heat running out across it as far as the
  /// blast reaches, [radius], fire flung every way, embers falling back and
  /// dark smoke rolling up after.
  static Component explosion(Vector2 at,
          {required double radius, required int priority}) =>
      _burst(at, priority, [
        _glow(radius, lifespan: .3),
        for (var i = 0; i < 16; i++)
          _pixel(
            i.isEven ? _soot : _ash,
            size: i.isEven ? 8 : 6,
            grow: 1.8,
            lifespan: _random.between(1, 1.6),
            position: _scatter(radius / 3),
            speed: _outwards(_random.between(5, 25)) +
                Vector2(0, _random.between(-36, -14)),
            acceleration: Vector2(0, -8),
          ),
        _ring(radius, lifespan: .25),
        for (var i = 0; i < 9; i++)
          _pixel(
            _fire[i % 3],
            size: _random.between(8, 12),
            grow: 1.6,
            lifespan: _random.between(.18, .32),
            position: _scatter(8),
            speed: _outwards(_random.between(20, 55)) + Vector2(0, -20),
          ),
        _pixel(_flashCore, size: 18, lifespan: .07, fade: false),
        for (var i = 0; i < 24; i++)
          _pixel(
            _fire[i % _fire.length],
            size: i.isEven ? 4 : 3,
            lifespan: _random.between(.25, .5),
            speed: _outwards(_random.between(50, 130)),
            acceleration: Vector2(0, -40),
          ),
        for (var i = 0; i < 14; i++)
          _pixel(
            _fire[i % 2],
            size: i.isEven ? 2 : 1,
            lifespan: _random.between(.45, .8),
            speed: _outwards(_random.between(100, 200)) + Vector2(0, -70),
            acceleration: Vector2(0, 280),
          ),
      ]);

  /// A couple of sparks spitting from a burning fuse at [at], and a wisp of
  /// its smoke.
  static Component fuseSparks(Vector2 at, {required int priority}) =>
      _burst(at, priority, [
        for (var i = 0; i < 2; i++)
          _pixel(
            _flashSparks[i % _flashSparks.length],
            lifespan: _random.between(.08, .18),
            speed: Vector2(_random.between(-40, 40), _random.between(-60, -15)),
            acceleration: Vector2(0, 160),
          ),
        _pixel(
          _smoke,
          size: 2,
          lifespan: _random.between(.3, .5),
          speed: Vector2(_random.between(-6, 6), _random.between(-18, -10)),
        ),
      ]);

  /// A puff of steam and smoke from a locomotive's stack at [at], rising
  /// and spreading as it fades: a big one as it runs, a wisp as it stands.
  static Component steam(Vector2 at,
          {required int priority, bool heavy = true}) =>
      _burst(at, priority, [
        for (var i = 0; i < (heavy ? 4 : 2); i++)
          _pixel(
            i.isEven ? _smoke : _ash,
            size: heavy ? 4 : 3,
            grow: 2.5,
            lifespan: _random.between(.6, 1.1),
            position: Vector2(_random.between(-2, 2), 0),
            speed: Vector2(_random.between(-12, 12), _random.between(-50, -25)),
            acceleration: Vector2(0, 18),
          ),
      ]);

  /// A few streaks of sand blown right past [at], as by the gust that rolls
  /// a tumbleweed.
  static Component gust(Vector2 at, {required int priority}) =>
      _burst(at, priority, [
        for (var i = 0; i < 3; i++)
          AcceleratedParticle(
            lifespan: _random.between(.3, .55),
            position:
                Vector2(_random.between(-20, 20), _random.between(-14, 2)),
            speed: Vector2(_random.between(150, 230), _random.between(-4, 4)),
            child: _streak(_random.between(4, 10)),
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
          speed: Vector2(-facing * _random.between(10, 25), -40),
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

  /// One square pixel that moves and fades out over its [lifespan],
  /// growing to [grow] times its [size] as it goes.
  static Particle _pixel(
    Color color, {
    required double lifespan,
    double size = 1,
    double grow = 1,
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
          if (grow == 1) {
            canvas.drawRect(rect, paint);
          } else {
            final side = size * (1 + (grow - 1) * particle.progress);
            canvas.drawRect(
                Rect.fromCenter(center: Offset.zero, width: side, height: side),
                paint);
          }
        },
      ),
    );
  }

  /// The ground around a blast lit up by it for a moment, out to most of
  /// [radius].
  static Particle _glow(double radius, {required double lifespan}) {
    final paint = Paint()..isAntiAlias = false;
    final area = Rect.fromCenter(
        center: Offset.zero,
        width: radius * 1.4,
        height: radius * 1.4 * _groundSlant);
    return ComputedParticle(
      lifespan: lifespan,
      renderer: (canvas, particle) {
        paint.color = _fire[1].withValues(alpha: .4 * (1 - particle.progress));
        canvas.drawOval(area, paint);
      },
    );
  }

  /// A ring flat on the ground growing out to [radius] and fading as it
  /// goes, its edge in whole pixels.
  static Particle _ring(double radius, {required double lifespan}) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..isAntiAlias = false;
    return ComputedParticle(
      lifespan: lifespan,
      renderer: (canvas, particle) {
        final progress = particle.progress;
        final reach = radius * (1 - (1 - progress) * (1 - progress));
        paint.color = _heat.withValues(alpha: .8 * (1 - progress));
        canvas.drawOval(
          Rect.fromCenter(
              center: Offset.zero,
              width: reach * 2,
              height: reach * 2 * _groundSlant),
          paint,
        );
      },
    );
  }

  /// A thin line of sand [length] long, fading in and out.
  static Particle _streak(double length) {
    final paint = Paint()..isAntiAlias = false;
    final rect = Rect.fromLTWH(-length / 2, 0, length, 1);
    return ComputedParticle(
      renderer: (canvas, particle) {
        final progress = particle.progress;
        paint.color = _sand.withValues(alpha: .6 * sin(progress * pi));
        canvas.drawRect(rect, paint);
      },
    );
  }

  /// [speed] in a direction picked at random across the ground.
  static Vector2 _outwards(double speed) {
    final angle = _random.nextDouble() * 2 * pi;
    return Vector2(cos(angle), sin(angle) * _groundSlant) * speed;
  }

  /// A point at random up to [reach] from the middle, across the ground.
  static Vector2 _scatter(double reach) =>
      _outwards(_random.nextDouble() * reach);

  /// [color] in shadow, for the far sides of pieces.
  static Color _shaded(Color color) =>
      Color.lerp(color, const Color(0xFF000000), .4)!;
}
