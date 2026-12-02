import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/audio/game_audio.dart';
import 'package:simple_western/behavioral/between.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/prioritized.dart';
import 'package:simple_western/behavioral/skittish.dart';
import 'package:simple_western/effect/pixel_effects.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/game_app.dart';
import 'package:simple_western/object/rail_car.dart';
import 'package:simple_western/scene/darkness.dart';

/// A train's run along the railroad: when it sets off, past a wall, which
/// way it goes and whether it stops at the station.
typedef TrainRun = ({double start, bool eastbound, bool stops});

/// The cars of a train, from the front: the locomotive, its tender and
/// two cars, each with its image and the ground it takes. Each image has
/// two rows, facing right and facing left.
const _cars = [
  ('objects/locomotive.png', (76.0, 40.0)),
  ('objects/tender.png', (44.0, 28.0)),
  ('objects/coach.png', (68.0, 34.0)),
  ('objects/boxcar.png', (68.0, 34.0)),
];

/// The railroad's trains, one at a time. Each whistles from far past a
/// wall, so everyone gets off the rails, rings the crossing signals at
/// both walls and comes through the arena along the rails, then goes out
/// past the other wall. About every other one stops at the station a while
/// first, its cars a wall across the middle of the arena. Whoever is on the
/// rails when a train comes is run down.
///
/// When the trains come and where they are depends on the timetable's seed
/// and the railroad's clock alone, so they run alike on every screen: in
/// an online match the host's clock sets the others' (see [syncClock]).
/// Each screen runs down only the fighters it drives.
class Railroad extends Component
    with HasGameReference<GameApp>, ParentIsA<PositionComponent>, Glow {
  /// How fast a train runs, how quickly it slows down for the station and
  /// gets going again, and how long it stands there.
  static const speed = 240.0;
  static const _braking = 180.0;
  static const _standTime = 5.0;

  /// How long before its front reaches the wall a train whistles, and so
  /// how far past the wall it sets off; it goes as far past the other one.
  static const warning = 2.5;
  static const _lead = speed * warning;

  /// How long after the match starts the first train sets off, and how
  /// long the railroad stays quiet between one train and the next.
  static const _firstTrain = (least: 6.0, most: 10.0);
  static const _quiet = (least: 6.0, most: 12.0);

  /// Room between one car and the next.
  static const _coupling = 2.0;

  /// How often the locomotive puffs, running and standing.
  static const _puffEvery = .07;
  static const _standingPuffEvery = .4;

  /// Where the locomotive's stack is, from the top of its front end, and
  /// where its headlamp is, and how far ahead and how wide its beam
  /// lights the night.
  static const _stack = (back: 18.0, height: 2.0);
  static const _headlamp = (back: 6.0, height: 10.0);
  static const _beam = (ahead: 26.0, reach: 64.0);

  /// How long each of the crossing signal's lamps stays lit in turn.
  static const _blinkTime = .35;

  /// Where cars wait between trains, far from anything.
  static const _parked = -10000.0;

  final Rect _band;
  final double _width;
  final Timetable _timetable;

  final List<RailCar> _train = [];
  final List<CrossingSignal> _signals = [];

  double _time = 0;
  TrainRun? _run;
  bool _whistledOff = false;
  double _sincePuff = 0;

  /// Whether a train is coming or still in the arena: the signals ring.
  bool _ringing = false;

  /// A railroad along [band], across an arena [width] wide, its trains
  /// coming as the timetable rolled from [seed] says.
  Railroad({required Rect band, required double width, required int seed})
      : _band = band,
        _width = width,
        _timetable = Timetable(seed, width: width);

  /// How long the whole train is, from the front of the locomotive to the
  /// back of the last car.
  static final double length = _cars.fold(0.0, (sum, car) => sum + car.$2.$1) +
      _coupling * (_cars.length - 1);

  /// How far the clock may be off the host's before it is set to it: a
  /// message's way over the network is less.
  static const _clockSlack = .1;

  /// How long the railroad has run, which says where its trains are.
  double get clock => _time;

  /// Sets the clock to the host's [time], unless it is that already, near
  /// enough: a screen that froze in the background, or started late, sees
  /// the trains where the host does again.
  void syncClock(double time) {
    if ((time - _time).abs() > _clockSlack) {
      _time = time;
    }
  }

  /// How far the front of a train has come since it set off, and how fast
  /// it goes, [time] seconds into its run across an arena [width] wide. A
  /// train that [stops] slows down to stand a while with its middle by the
  /// middle of the arena, then gets going again.
  static ({double distance, double speed}) runAt(double time,
      {required bool stops, required double width}) {
    if (!stops) {
      return (distance: speed * time, speed: speed);
    }

    final stop = _stopDistance(width);
    final brakingTime = speed / _braking;
    final brakingDistance = speed * brakingTime / 2;
    final arriving = (stop - brakingDistance) / speed;
    if (time < arriving) {
      return (distance: speed * time, speed: speed);
    }
    var t = time - arriving;
    if (t < brakingTime) {
      return (
        distance: stop - brakingDistance + speed * t - _braking * t * t / 2,
        speed: speed - _braking * t,
      );
    }
    t -= brakingTime;
    if (t < _standTime) {
      return (distance: stop, speed: 0);
    }
    t -= _standTime;
    if (t < brakingTime) {
      return (distance: stop + _braking * t * t / 2, speed: _braking * t);
    }
    t -= brakingTime;
    return (distance: stop + brakingDistance + speed * t, speed: speed);
  }

  /// How long into its run across an arena [width] wide a train that stops
  /// at the station gets going again.
  static double departureTime({required double width}) =>
      (_stopDistance(width) - speed * speed / _braking / 2) / speed +
      speed / _braking +
      _standTime;

  /// How long a train's run takes, from setting off past one wall until
  /// its last car is as far past the other, across an arena [width] wide.
  static double runTime({required bool stops, required double width}) {
    final end = _lead + width + length + _lead;
    if (!stops) {
      return end / speed;
    }
    final brakingTime = speed / _braking;
    return end / speed + brakingTime + _standTime;
  }

  /// How far the front of a train that stops at the station has come when
  /// it stands: its middle by the middle of the arena.
  static double _stopDistance(double width) => _lead + width / 2 + length / 2;

  /// Whether a train is coming, or still in the arena, and the ground
  /// [footprint] stands on is on the rails, or about to be: time to get off
  /// them.
  bool threatens(Rect footprint) =>
      _ringing && footprint.overlaps(_band.inflate(4));

  /// The ground the rails and the trains take.
  Rect get band => _band;

  @override
  Offset? get glowCentre {
    final run = _run;
    if (run == null || _train.isEmpty) {
      return null;
    }
    final engine = _train.first;
    final x = run.eastbound
        ? engine.position.x + engine.size.x - _headlamp.back + _beam.ahead
        : engine.position.x + _headlamp.back - _beam.ahead;
    return Offset(x, engine.position.y + _headlamp.height);
  }

  @override
  double get glowRadius => _beam.reach;

  @override
  Future<void> onLoad() async {
    for (final (asset, (width, height)) in _cars) {
      _train.add(RailCar(asset, Vector2(width, height),
          rows: 2, position: Vector2(_parked, _band.bottom - height)));
    }
    _signals.addAll([
      CrossingSignal(Vector2(-CrossingSignal.ground.x - CrossingSignal.wallRoom,
          _band.top - CrossingSignal.ground.y)),
      CrossingSignal(Vector2(_width + CrossingSignal.wallRoom,
          _band.top - CrossingSignal.ground.y)),
    ]);
    await parent.addAll([..._train, ..._signals]);

    await super.onLoad();
  }

  @override
  void update(double dt) {
    super.update(dt);

    _time += dt;
    final run = _timetable.runAt(_time);
    if (run != _run) {
      _run = run;
      if (run != null) {
        _setOff(run);
      }
    }
    if (run == null) {
      _ringing = false;
      for (final signal in _signals) {
        signal.lit = null;
      }
      return;
    }

    final t = _time - run.start;
    final (:distance, speed: pace) = runAt(t, stops: run.stops, width: _width);
    _place(run, distance);
    _ring(run, distance, t);

    if (run.stops &&
        !_whistledOff &&
        t >= departureTime(width: _width) - _departureWhistle) {
      _whistledOff = true;
      game.audio.play(Sound.whistle, volume: .6);
    }
    if (pace > 0) {
      _runDown();
    }
    _puff(dt, run, moving: pace > 0);
  }

  /// How long before it gets going again a standing train whistles.
  static const _departureWhistle = .8;

  /// Sets the train off past a wall, whistling: the horses there bolt and
  /// the crows fly off.
  void _setOff(TrainRun run) {
    _whistledOff = false;
    for (final car in _train) {
      car.facesLeft = !run.eastbound;
    }
    game.audio.play(Sound.whistle);
    final from = Vector2(run.eastbound ? 0 : _width, _band.center.dy);
    for (final child in parent.children.whereType<Skittish>().toList()) {
      child.startle(from);
    }
  }

  /// Puts each car where it is with the front [distance] from where the
  /// train set off.
  void _place(TrainRun run, double distance) {
    final front = run.eastbound ? -_lead + distance : _width + _lead - distance;
    var behind = 0.0;
    for (final car in _train) {
      final width = car.size.x;
      car.position.x = run.eastbound
          ? (front - behind - width).roundToDouble()
          : (front + behind).roundToDouble();
      behind += width + _coupling;
    }
  }

  /// Rings the crossing signals from the whistle until the last car is out
  /// of the arena, their two lamps lit in turn.
  void _ring(TrainRun run, double distance, double t) {
    final tail = distance - _lead - length;
    _ringing = tail < _width;
    final lamp = (t / _blinkTime).floor() % 2;
    for (final signal in _signals) {
      signal.lit = _ringing ? lamp : null;
    }
  }

  /// Runs down whoever living stands on the rails where a car rolls.
  void _runDown() {
    // Another screen moves its own fighters and reports where they are.
    final living = [
      for (final child in parent.children)
        if (child is Player && !child.isRemote && !child.eliminated) child,
    ];
    if (living.isEmpty) {
      return;
    }
    for (final car in _train) {
      for (final player in car.runDown(living)) {
        final body = player.body;
        player.flinch(car.footprint.center.dx < body.center.dx ? 1 : -1);
        parent.add(PixelEffects.bloodHit(
            Vector2(body.center.dx, body.center.dy),
            car.footprint.center.dx < body.center.dx ? 1 : -1,
            priority: Prioritized.overArena));
        game.audio.play(Sound.hit);
        player.damage(player.hp);
      }
    }
  }

  /// Steam from the locomotive's stack: puffing hard as it runs, now and
  /// then as it stands.
  void _puff(double dt, TrainRun run, {required bool moving}) {
    _sincePuff += dt;
    if (_sincePuff < (moving ? _puffEvery : _standingPuffEvery)) {
      return;
    }
    _sincePuff = 0;
    final engine = _train.first;
    final x = run.eastbound
        ? engine.position.x + engine.size.x - _stack.back
        : engine.position.x + _stack.back;
    // Only where it shows: the far side of a wide screen at most.
    if (x < -_width || x > _width * 2) {
      return;
    }
    parent.add(PixelEffects.steam(Vector2(x, engine.position.y - _stack.height),
        priority: Prioritized.overArena, heavy: moving));
  }
}

/// When the railroad's trains come, which way each goes and whether it
/// stops at the station: rolled from a seed, the same on every screen.
/// The first comes a little after the match starts, the next ones each a
/// while after the last is gone, from the other side.
class Timetable {
  final Random _random;
  final double _width;
  final List<TrainRun> _runs = [];
  late bool _eastbound = _random.nextBool();

  Timetable(int seed, {required double width})
      : _random = Random(seed),
        _width = width;

  /// The train under way [time] seconds into the match, or null when none
  /// is.
  TrainRun? runAt(double time) {
    while (_runs.isEmpty || _runs.last.start <= time) {
      _runs.add(_next());
    }
    for (final run in _runs.reversed) {
      if (run.start <= time) {
        final end =
            run.start + Railroad.runTime(stops: run.stops, width: _width);
        return time < end ? run : null;
      }
    }
    return null;
  }

  TrainRun _next() {
    final last = _runs.lastOrNull;
    final start = last == null
        ? _random.between(Railroad._firstTrain.least, Railroad._firstTrain.most)
        : last.start +
            Railroad.runTime(stops: last.stops, width: _width) +
            _random.between(Railroad._quiet.least, Railroad._quiet.most);
    final run =
        (start: start, eastbound: _eastbound, stops: _random.nextBool());
    _eastbound = !_eastbound;
    return run;
  }
}

/// A crossing signal past a wall, by the rails: a post with a crossbuck
/// and two red lamps that light in turn while a train is coming.
class CrossingSignal extends PositionComponent with Prioritized, Glow {
  static const asset = 'objects/crossing.png';

  /// The ground the post takes, and how far from the wall it stands.
  static final ground = Vector2(16, 10);
  static const wallRoom = 14.0;

  /// Where the lamps are drawn over the image, from its top-left, and how
  /// big: the left one and the right one.
  static const _lamps = [Offset(1, 15), Offset(11, 15)];
  static const _lampSize = 4.0;
  static const _lampColor = Color(0xFFFF4A2E);
  static const _glowReach = 30.0;
  static const _lampCore = Color(0xFFFFC9A0);

  /// Which lamp is lit, 0 or 1, or null when neither is.
  int? lit;

  late final Sprite _sprite;
  late final Vector2 _drawnSize;
  late final Vector2 _drawnAt;
  final Paint _paint = Paint()..isAntiAlias = false;

  CrossingSignal(Vector2 position) : super(position: position, size: ground);

  @override
  Future<void> onLoad() async {
    _sprite = await Sprite.load(asset);
    _drawnSize = _sprite.originalSize / 2;
    // Whole units keep the pixels even; the bottom row is the shadow.
    _drawnAt = Vector2((size.x / 2 - _drawnSize.x / 2).roundToDouble(),
        (size.y - _drawnSize.y + 1).roundToDouble());

    await super.onLoad();
  }

  @override
  double get glowRadius => _glowReach;

  @override
  Color get glowColor => _lampColor;

  /// Where the lit lamp's middle is, in the arena, if one is.
  @override
  Offset? get glowCentre {
    final lamp = lit;
    if (lamp == null) {
      return null;
    }
    return Offset(position.x + _drawnAt.x, position.y + _drawnAt.y) +
        _lamps[lamp] +
        const Offset(_lampSize / 2, _lampSize / 2);
  }

  @override
  void render(Canvas canvas) {
    _sprite.render(canvas, position: _drawnAt, size: _drawnSize);

    final lamp = lit;
    if (lamp == null) {
      return;
    }
    final at = _lamps[lamp] + Offset(_drawnAt.x, _drawnAt.y);
    _paint.color = _lampColor;
    canvas.drawRect(at & const Size(_lampSize, _lampSize), _paint);
    _paint.color = _lampCore;
    canvas.drawRect(
        Rect.fromLTWH(at.dx + 1, at.dy + 1, _lampSize - 2, _lampSize - 2),
        _paint);
  }
}
