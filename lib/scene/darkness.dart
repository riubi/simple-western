import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/rendering.dart';
import 'package:simple_western/behavioral/shadowable.dart';
import 'package:simple_western/config/team.dart';
import 'package:simple_western/entity/player.dart';

/// Something that gives light at night: a lamp, a muzzle flash, a blast, a
/// fuse, a bullet in flight.
mixin Glow on Component {
  /// Where the light's middle is, in the arena, or null while it gives
  /// none.
  Offset? get glowCentre;

  /// How far the light reaches across the ground.
  double get glowRadius;

  /// How bright it is now, from 1 down to 0, out.
  double get glowStrength => 1;

  /// The light's own colour, which tints what it lights a little.
  Color get glowColor => Darkness.lampLight;
}

/// A flash of light fading out over a moment, as a muzzle flash's or a
/// blast's.
class LightFlash extends Component with Glow {
  final Offset _centre;
  final double _radius;
  final double _time;
  double _age = 0;

  LightFlash(this._centre, {required double radius, required double time})
      : _radius = radius,
        _time = time;

  @override
  Offset? get glowCentre => _centre;

  @override
  double get glowRadius => _radius;

  @override
  double get glowStrength => max(0, 1 - _age / _time);

  @override
  Color get glowColor => Darkness.flashLight;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= _time) {
      removeFromParent();
    }
  }
}

/// Draws a fighter only as much as the night shows it: fully by day and
/// for its own side, fading in the dark for the other.
class NightFade extends Decorator {
  /// How much of the fighter shows, from 1, all, to 0, nothing.
  double opacity = 1;

  /// Where the fighter, its shadow and its bars are drawn, round it.
  final Rect _bounds;
  final Paint _paint = Paint();

  NightFade(this._bounds);

  @override
  void apply(void Function(Canvas) draw, Canvas canvas) {
    if (opacity >= 1) {
      draw(canvas);
    } else if (opacity > 0) {
      _paint.color = Color.fromRGBO(0, 0, 0, opacity);
      canvas.saveLayer(_bounds, _paint);
      draw(canvas);
      canvas.restore();
    }
  }
}

/// A light as the darkness draws it: where, how far it reaches and how
/// bright it is, its colour, and whether it shows the fighters it lights,
/// as the moon's glow in the sky doesn't.
typedef _Light = ({
  Offset centre,
  double radius,
  double strength,
  Color color,
  bool reveals,
});

/// Night over the arena: everything dark, the sky a deep blue with stars
/// out, but for a pool of light around each lamp, flash, blast, burning
/// fuse and bullet in flight, fading softly into the dark. The fighters of
/// the side played on this screen show through the dark, dimly, without
/// lighting anything round them; the other side's show only in the light,
/// fading in and out of it. Bots don't see a fighter in the dark unless
/// near, or it fires.
///
/// Added to the arena, it uses the arena's units, and covers the whole
/// screen, the sky too.
class Darkness extends Component
    with HasGameReference, ParentIsA<PositionComponent> {
  /// The colours of a lamp's light and of a flash's.
  static const lampLight = Color(0xFFFFB85A);
  static const flashLight = Color(0xFFFFE2A0);

  /// Over the arena, and over the shade outside it.
  static const _priority = (1 << 20) + 1;

  /// How dark the ground and the sky are.
  static const _ground = Color.fromRGBO(8, 10, 32, .83);
  static const _sky = Color.fromRGBO(12, 14, 48, .76);

  /// How flat a pool of light lies on the ground: a little less tall than
  /// wide.
  static const _flatten = .75;

  /// How far out, as a share of its reach, a light is as bright as at its
  /// middle, before fading to nothing at its reach.
  static const _core = .1;

  /// How many steps a light's fade is drawn in, out from its middle.
  static const _fadeStops = 16;

  /// How much of its own colour a light tints what it lights, at most.
  static const _tint = .15;

  /// Brightness is drawn in this many steps.
  static const _steps = 32;

  /// How lit a fighter has to be for bots to see it, and how long its shot
  /// shows them where it is.
  static const _seenAt = .45;
  static const shotShows = 1.0;

  /// How lit a fighter of the other side has to be to begin to show, and
  /// to show fully; how quickly it comes into sight and fades out of it.
  static const _showsFrom = .12;
  static const _showsAt = .45;
  static const _fadeInTime = .08;
  static const _fadeOutTime = .35;

  /// How much the fighters of the side played here show through the dark.
  static const _friendsShow = .6;

  /// How far round what stands in front of a fighter it is drawn: up to a
  /// tall lamp's or car's top.
  static const _frontRoom = (side: 40.0, top: 100.0, bottom: 8.0);

  /// How far past the screen the darkness is drawn, so its edge doesn't
  /// show while the match shakes.
  static const _margin = 8.0;

  /// The stars: how many, how high the lowest are, over the tops of the
  /// mesas and the buildings, and how high the highest; how often they
  /// twinkle.
  static const _starCount = 140;
  static const _lowestStar = -130.0;
  static const _highestStar = -420.0;
  static const _starSpread = 1600.0;
  static const _twinkleTime = .6;

  /// The moon, where the sky shows it, and how far its light reaches.
  final Offset? _moon;
  static const _moonGlow = 18.0;

  final List<_Light> _lights = [];
  final List<Player> _players = [];
  final Set<Team> _friends = {};
  final Paint _layer = Paint();
  final Paint _groundPaint = Paint()..color = _ground;
  final Paint _skyPaint = Paint()..color = _sky;
  final Paint _starPaint = Paint()..isAntiAlias = false;
  final Paint _friendCut = Paint()
    ..blendMode = BlendMode.dstOut
    ..color = const Color.fromRGBO(0, 0, 0, _friendsShow);
  final Paint _erase = Paint()..blendMode = BlendMode.dstOut;
  final Map<int, Paint> _cuts = {};
  final Map<(int, int), Paint> _tints = {};
  late final List<(Offset, bool)> _stars;
  double _time = 0;

  /// Whether the night has fallen on the fighters yet: the first update
  /// hides the other side at once, rather than fading it out.
  bool _fallen = false;

  /// Whether the stars show over the horizon: not under a roof.
  final bool _starry;

  /// The night over the arena it is added to, the moon at [moon] in the
  /// sky, if it shows, and the [stars], unless under a roof.
  Darkness({Offset? moon, bool stars = true})
      : _moon = moon,
        _starry = stars,
        super(priority: _priority);

  /// The night over [arena], if it is dark.
  static Darkness? of(Component? arena) =>
      arena?.children.whereType<Darkness>().firstOrNull;

  /// Lights up [arena] around [centre] for a moment, out to [radius], if
  /// it is dark: a muzzle flash's light or a blast's.
  static void flash(Component? arena, Offset centre,
      {required double radius, required double time}) {
    if (of(arena) != null) {
      arena!.add(LightFlash(centre, radius: radius, time: time));
    }
  }

  @override
  Future<void> onLoad() async {
    final random = Random();
    _stars = [
      for (var i = 0; i < _starCount; i++)
        (
          Offset(
            (random.nextDouble() - .5) * _starSpread + parent.size.x / 2,
            _lowestStar + random.nextDouble() * (_highestStar - _lowestStar),
          ),
          random.nextInt(5) == 0,
        ),
    ];

    await super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);

    _time += dt;
    _lights.clear();
    _players.clear();
    for (final child in parent.children) {
      if (child is Glow) {
        final centre = child.glowCentre;
        final strength = child.glowStrength;
        if (centre != null && strength > 0) {
          _lights.add((
            centre: centre,
            radius: child.glowRadius,
            strength: min(1, strength),
            color: child.glowColor,
            reveals: true,
          ));
        }
      } else if (child is Player) {
        _players.add(child);
      }
    }
    final moon = _moon;
    if (moon != null) {
      _lights.add((
        centre: moon,
        radius: _moonGlow,
        strength: 1,
        color: lampLight,
        reveals: false,
      ));
    }

    _friends
      ..clear()
      ..addAll([
        for (final player in _players)
          if (player.isLocalPerson) player.team,
      ]);
    for (final player in _players) {
      _fade(player, _fallen ? dt : double.infinity);
    }
    _fallen = true;
  }

  /// Whether [player] is of the side played on this screen.
  bool isFriend(Player player) => _friends.contains(player.team);

  /// Shows [player] if it is a friend; if not, fades it in as the light
  /// finds it, and out as it goes dark.
  void _fade(Player player, double dt) {
    final fade = player.nightFade;
    final target =
        isFriend(player) ? 1.0 : _shownBy(lightAt(player.body.center));
    fade.opacity = target > fade.opacity
        ? min(target, fade.opacity + dt / _fadeInTime)
        : max(target, fade.opacity - dt / _fadeOutTime);
  }

  /// How much of a fighter of the other side shows, lit [light].
  static double _shownBy(double light) {
    final share =
        ((light - _showsFrom) / (_showsAt - _showsFrom)).clamp(0.0, 1.0);
    return share * share * (3 - 2 * share);
  }

  /// How lit [point] in the arena is, from 0, dark, to 1, by the lights
  /// that show the fighters they light.
  double lightAt(Offset point) {
    var lit = 0.0;
    for (final light in _lights) {
      if (light.reveals) {
        lit = max(
            lit,
            light.strength *
                lightOf(point, centre: light.centre, radius: light.radius));
      }
    }
    return lit;
  }

  /// How much a light at [centre] reaching [radius] lights [point]: fully
  /// near its middle, less and less further out, and not at all past its
  /// reach.
  static double lightOf(Offset point,
      {required Offset centre, required double radius}) {
    final dx = (point.dx - centre.dx) / radius;
    final dy = (point.dy - centre.dy) / (radius * _flatten);
    return _falloff(sqrt(dx * dx + dy * dy));
  }

  /// How lit it is [distance] out from a light, as a share of its reach.
  static double _falloff(double distance) {
    if (distance >= 1) {
      return 0;
    }
    final out = max(0.0, (distance - _core) / (1 - _core));
    final left = 1 - out * out;
    return left * left;
  }

  /// Whether bots can see [player]: in the light, or just after it fired,
  /// its muzzle flash showing where it is.
  bool reveals(Player player) =>
      player.sinceShot < shotShows || lightAt(player.body.center) >= _seenAt;

  @override
  void render(Canvas canvas) {
    final screen = Rect.fromPoints(
      parent.absoluteToLocal(Vector2.zero()).toOffset(),
      parent.absoluteToLocal(game.size).toOffset(),
    ).inflate(_margin);

    canvas.saveLayer(screen, _layer);
    if (screen.top < 0) {
      canvas.drawRect(
          Rect.fromLTRB(
              screen.left, screen.top, screen.right, min(0, screen.bottom)),
          _skyPaint);
    }
    if (screen.bottom > 0) {
      canvas.drawRect(
          Rect.fromLTRB(
              screen.left, max(0, screen.top), screen.right, screen.bottom),
          _groundPaint);
    }
    for (final light in _lights) {
      _pool(canvas, light, _cutOf(_step(light.strength)));
    }
    for (final player in _players) {
      if (isFriend(player)) {
        _showThrough(canvas, player);
      }
    }
    canvas.restore();

    for (final light in _lights) {
      final step = _step(light.strength);
      if (step > 0) {
        _pool(canvas, light, _tintOf(light.color, step));
      }
    }
    _drawStars(canvas, screen);
  }

  /// Lifts the darkness off [friend]'s figure, but for where what stands
  /// in front of it hides it, so it shows dimly without lighting the
  /// ground round it.
  void _showThrough(Canvas canvas, Player friend) {
    final bounds = friend.toRect().inflate(Player.drawnRoom);
    final layers = canvas.getSaveCount();
    try {
      Shadowable.castShadows = false;
      canvas.saveLayer(bounds, _friendCut);
      friend.renderTree(canvas);
      canvas.saveLayer(bounds, _erase);
      for (final child in parent.children) {
        if (child is PositionComponent &&
            child != friend &&
            child.priority > friend.priority &&
            child.priority < priority &&
            _reachOf(child).overlaps(bounds)) {
          child.renderTree(canvas);
        }
      }
    } finally {
      canvas.restoreToCount(layers);
      Shadowable.castShadows = true;
    }
  }

  /// Where [component] may be drawn: round it, and up to a tall figure's
  /// top.
  static Rect _reachOf(PositionComponent component) {
    final rect = component.toRect();
    return Rect.fromLTRB(
      rect.left - _frontRoom.side,
      rect.top - _frontRoom.top,
      rect.right + _frontRoom.side,
      rect.bottom + _frontRoom.bottom,
    );
  }

  static int _step(double strength) => (strength * _steps).round();

  /// Draws a pool of light with [paint].
  void _pool(Canvas canvas, _Light light, Paint paint) {
    canvas
      ..save()
      ..translate(light.centre.dx, light.centre.dy)
      ..scale(light.radius, light.radius * _flatten)
      ..drawCircle(Offset.zero, 1, paint)
      ..restore();
  }

  /// What lifts the darkness off a light's pool, at [step] of its full
  /// brightness.
  Paint _cutOf(int step) => _cuts.putIfAbsent(
      step,
      () => Paint()
        ..blendMode = BlendMode.dstOut
        ..shader = _fading(const Color(0xFF000000), step / _steps));

  /// What tints a light's pool in its [color], at [step] of its full
  /// brightness.
  Paint _tintOf(Color color, int step) => _tints.putIfAbsent(
      (color.toARGB32(), step),
      () => Paint()..shader = _fading(color, _tint * step / _steps));

  /// A gradient over a circle of radius 1 in [color], as opaque as the
  /// light is at each distance from its middle, times [share].
  static Shader _fading(Color color, double share) {
    final colors = <Color>[];
    final stops = <double>[];
    for (var i = 0; i <= _fadeStops; i++) {
      final distance = i / _fadeStops;
      colors.add(color.withValues(alpha: _falloff(distance) * share));
      stops.add(distance);
    }
    return Gradient.radial(Offset.zero, 1, colors, stops);
  }

  /// The stars over the horizon, a few of them twinkling.
  void _drawStars(Canvas canvas, Rect screen) {
    if (!_starry || screen.top > _lowestStar) {
      return;
    }
    final twinkle = (_time / _twinkleTime).floor();
    for (final (i, (at, bright)) in _stars.indexed) {
      if (!screen.contains(at)) {
        continue;
      }
      final dim = (i + twinkle) % 7 == 0;
      _starPaint.color = Color.fromRGBO(255, 244, 214, dim ? .35 : .85);
      canvas.drawRect(
          Rect.fromLTWH(at.dx.roundToDouble(), at.dy.roundToDouble(),
              bright ? 2 : 1, bright ? 2 : 1),
          _starPaint);
    }
  }
}
