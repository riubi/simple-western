import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/footprint.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/behavioral/obstaclable.dart';
import 'package:simple_western/config/bot_skill.dart';
import 'package:simple_western/config/key_binding_set.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/weapon.dart';
import 'package:simple_western/effect/blast.dart';
import 'package:simple_western/entity/bullet.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/object/common_object.dart';
import 'package:simple_western/object/dynamite.dart';
import 'package:simple_western/object/rail_car.dart';
import 'package:simple_western/object/railroad.dart';
import 'package:simple_western/scene/darkness.dart';

/// A computer-controlled player. It drives the same states as the keyboard.
class Bot extends Player {
  static const double _maxExtraReactionTime = 1.0;

  /// How long past a shot leaving, or a full reload, the bot holds the key.
  static const double _actionMargin = .05;

  static const double _changeDirectionCooldown = 1.0;

  /// How much quicker or slower than its skill each bot thinks and turns,
  /// at most, and how late, at most, any one thought comes on top: two
  /// bots of one skill set off alike, but don't keep in step.
  static const double _temperSpread = .3;
  static const double _thinkJitter = .1;

  /// The bot walks across until it is this far inside its gun's reach, so
  /// a step back doesn't take it out of it, and up to a share of the reach
  /// more, as each bot likes.
  static const double _reachMargin = 30;
  static const double _closeInShare = .2;

  /// Another enemy has to be this much nearer than the bot's target to
  /// take its place, so the bot doesn't swing between two about as far.
  static const double _retargetMargin = 40;

  /// How long the bot steps off its target's line before it reloads, at
  /// least and at most: reloading, it can neither move nor shoot.
  static const double _minSidestepTime = .3;
  static const double _maxSidestepTime = .5;
  static const double _acceptableDistanceY = 4;
  static const double _turnThreshold = 20;

  /// How slow the bot goes while it pushes against something, and for how
  /// long, before it counts as stuck.
  static const double _stuckPace = .05;
  static const double _stuckTime = .25;

  /// The longest the bot steps aside to get round an obstacle, and round a
  /// wall or a corner, where there is nothing to get past.
  static const double _detourTime = 1.5;
  static const double _wallDetourTime = .5;

  /// Nearer than this to level with what it pushes against, the bot picks
  /// a side to step to at random.
  static const double _levelTolerance = 1;

  /// How much further than a blast reaches the bot keeps from a lit stick
  /// of dynamite it has noticed, how much further again it runs before it
  /// stops, and how far ahead it looks, walking, not to step back in.
  static const double _dynamiteRoom = 12;
  static const double _clearRoom = 10;
  static const double _lookAhead = 6;

  static const _movementActions = [
    ObjectState.up,
    ObjectState.left,
    ObjectState.right,
    ObjectState.down,
  ];

  final Iterable<Player> _targets;
  final BotSkill _skill;
  final Random _random;

  /// This bot's own pace against its skill's, and how deep into its gun's
  /// reach it walks.
  late final double _temper = 1 + (_random.nextDouble() - .5) * _temperSpread;
  late final double _directionCooldown = _changeDirectionCooldown * _temper;
  late final double _closeIn =
      _reachMargin + _random.nextDouble() * _closeInShare * weapon.reach;

  double _timeToAction = 0;
  double _timeSinceDirectionChange = 0;
  Player? _target;

  double _stuckFor = 0;

  /// Which way the bot steps aside, and for how much longer, while it gets
  /// round [_obstacle] in the direction [_push].
  ObjectState? _detour;
  double _detourLeft = 0;
  ObjectState? _push;
  Rect? _obstacle;

  /// Whether the step aside is off the target's line to reload, rather
  /// than round something in the way, and whether it turned back once,
  /// blocked.
  bool _sidestepping = false;
  bool _sidestepTurned = false;

  /// The lit stick of dynamite the bot runs from, and which way.
  _Flight? _flight;

  /// Whether the bot is getting off the rails, a train coming.
  bool _clearingRails = false;

  /// The railroad through the arena, if there is one.
  late final Railroad? _railroad =
      parent?.children.whereType<Railroad>().firstOrNull;

  /// The night over the arena, if it is dark.
  late final Darkness? _darkness = Darkness.of(parent);

  /// At night: how near the bot has to be to an enemy out of the light to
  /// make it out; where it last saw one; how near it has to come to that
  /// spot to give up looking there; and how long it looks about before it
  /// hears where they are and goes there.
  static const _nightSight = 110.0;
  static const _searchReach = 30.0;
  static const _searchTime = 3.0;
  Vector2? _lastSeen;
  double _sinceLead = _searchTime;

  Bot(PlayerAnimationSet animationSet,
      {required Iterable<Player> targets,
      BotSkill skill = BotSkill.duelist,
      Random? random,
      super.label})
      : _targets = targets,
        _skill = skill,
        _random = random ?? Random(),
        super(KeyBindingSet.none(), animationSet,
            maxHp: skill.hp, carriesDynamite: false);

  @override
  bool get isBot => true;

  /// How long the bot holds the trigger: until the shot of [weapon] leaves.
  static double shootingTime(Weapon weapon) =>
      _sum(weapon.shootTimes.take(PlayerAnimationSet.shotFrame)) +
      _actionMargin;

  /// How long the bot holds reload: until [weapon] is full from empty, the
  /// first round with the gun coming up and each next one a round of its
  /// own.
  static double reloadingTime(Weapon weapon) =>
      _sum(weapon.reloadTimes) +
      (weapon.clipSize - 1) * _sum(weapon.reloadTimes.skip(1)) +
      _actionMargin;

  static double _sum(Iterable<double> times) =>
      times.fold(0, (sum, time) => sum + time);

  /// Which way to step aside to get round [obstacle] when [mover] pushes
  /// against it: across the push, to the side of the obstacle the mover is
  /// nearer. Against a wall, with no [obstacle], either side.
  static ObjectState detourAround(Rect mover, Rect? obstacle,
      {required bool pushingAcross, required Random random}) {
    // Level with it, either side: two bots pushing into each other then
    // don't always slip the same way, and keep pushing as they go.
    final offset = obstacle == null
        ? 0.0
        : pushingAcross
            ? obstacle.center.dy - mover.center.dy
            : obstacle.center.dx - mover.center.dx;
    final towardsStart =
        offset.abs() < _levelTolerance ? random.nextBool() : offset > 0;
    return pushingAcross
        ? (towardsStart ? ObjectState.up : ObjectState.down)
        : (towardsStart ? ObjectState.left : ObjectState.right);
  }

  /// Whether a shot fired [from] a point across to [to] crosses [rect],
  /// one of its [pellets] or its one bullet straying by that much for every
  /// unit it flies. The straying is counted from [from], the middle of the
  /// shooter, rather than from the muzzle ahead of it, so a shotgun's fan
  /// is taken a little wide.
  static bool shotCrosses(
      Rect rect, Offset from, double to, List<double> pellets) {
    final left = max(rect.left, min(from.dx, to));
    final right = min(rect.right, max(from.dx, to));
    if (left >= right) {
      return false;
    }

    return pellets.any((drift) {
      final near = from.dy + drift * (left - from.dx).abs();
      final far = from.dy + drift * (right - from.dx).abs();
      return rect.top < max(near, far) + Bullet.thickness / 2 &&
          rect.bottom > min(near, far) - Bullet.thickness / 2;
    });
  }

  /// Whether the bot should go for an enemy [distance] away instead of its
  /// target, [targetDistance] away: only for one clearly nearer.
  static bool prefers(double distance, {required double targetDistance}) =>
      distance < targetDistance - _retargetMargin;

  /// Whether a blast at [spot] would reach [mover], or nearly.
  static bool isInBlastReach(Rect mover, Vector2 spot,
          {double room = _dynamiteRoom}) =>
      mover.distanceTo(spot.toOffset()) < Blast.radius + room;

  /// Whether a bot of [skill] has noticed a lit stick with [fuseLeft]: only
  /// once its sparks hurry and the bot has taken its time to react, so a
  /// slow one doesn't notice at all.
  static bool notices(double fuseLeft, BotSkill skill) =>
      fuseLeft <= Dynamite.hurryTime - skill.reactionTime;

  /// Which ways to go to get away from a blast at [spot]: across, and up
  /// or down, straight away from it.
  static Set<ObjectState> awayFrom(Rect mover, Vector2 spot) => {
        mover.center.dx < spot.x ? ObjectState.left : ObjectState.right,
        mover.center.dy < spot.y ? ObjectState.up : ObjectState.down,
      };

  /// Whether [mover], going [push], is past [obstacle], so it can turn back
  /// without walking into it again.
  static bool isPast(Rect mover, Rect obstacle, ObjectState push) =>
      switch (push) {
        ObjectState.right => mover.left >= obstacle.right,
        ObjectState.left => mover.right <= obstacle.left,
        ObjectState.down => mover.top >= obstacle.bottom,
        ObjectState.up => mover.bottom <= obstacle.top,
        _ => true,
      };

  @override
  void update(double dt) {
    if (eliminated) return;

    final sticks = _sticksNoticed();
    if (_fleeDynamite(sticks, dt) || _clearRails()) {
      super.update(dt);
      return;
    }

    _timeToAction -= dt;
    _timeSinceDirectionChange += dt;
    _sinceLead += dt;

    // In the dark it loses sight of its target, but not of where it was.
    final target = _target;
    if (target != null && !target.eliminated && !_sees(target)) {
      _lastSeen = target.position.clone();
      _target = null;
    }

    if (_target == null || _target!.eliminated) {
      _pickTarget();
    }

    // The last round is gone: let go of the trigger, or the shot goes round
    // again and clicks on the empty gun.
    if (gun.bullets == 0) {
      currentStates.remove(ObjectState.shoot);
    }

    if (_detour != null) {
      // Finishing a shot, the bot can't move: that isn't stepping aside.
      if (!animation.isBlocked) {
        _detourLeft -= dt;
      }
      final obstacle = _obstacle;
      if (_detourLeft <= 0 ||
          (obstacle != null && isPast(footprint, obstacle, _push!))) {
        _endDetour();
      }
    } else if (_timeToAction <= 0) {
      // An enemy that came nearer, maybe right in the way, comes first.
      _pickTarget();
      _checkAndTurnToTarget();
      if (_target != null) {
        _chaseOrShoot();
      } else if (_darkness != null) {
        _search();
      } else {
        _wanderRandomly();
      }
    }

    _stopOnTargetLine();
    _keepOutOfReach(sticks);

    super.update(dt);

    _watchForBeingStuck(dt);
  }

  /// The lit sticks of dynamite about that the bot has noticed.
  List<Dynamite> _sticksNoticed() => [
        for (final stick
            in parent?.children.query<Dynamite>() ?? const <Dynamite>[])
          if (notices(stick.fuseLeft, _skill)) stick,
      ];

  /// Runs from a stick it has noticed whose blast would reach it, dropping
  /// whatever it was doing, the same way until well clear or the stick goes
  /// off. Returns whether it runs.
  bool _fleeDynamite(List<Dynamite> sticks, double dt) {
    final body = footprint;
    var flight = _flight;
    if (flight != null && flight.isOver(body)) {
      // Clear: thinks again at once about what to do.
      flight = _flight = null;
      currentStates.clear();
      _thinkAgainNow();
    }

    if (flight == null) {
      final stick = sticks
          .where((stick) => isInBlastReach(body, stick.restingSpot))
          .firstOrNull;
      if (stick == null) {
        return false;
      }
      flight = _flight = _Flight(stick, awayFrom(body, stick.restingSpot));
      _dropDetour();
      _stuckFor = 0;
    } else if (!animation.isBlocked && pace <= _stuckPace) {
      // Up against a wall or cover that way: the other way up or down.
      _stuckFor += dt;
      if (_stuckFor >= _stuckTime) {
        _stuckFor = 0;
        flight.turnAlong();
      }
    } else {
      _stuckFor = 0;
    }

    currentStates
      ..clear()
      ..addAll(flight.way);
    return true;
  }

  /// Steps nowhere that takes it into the reach of a stick it has noticed:
  /// it waits there, shooting if it can, until the stick goes off.
  void _keepOutOfReach(List<Dynamite> sticks) {
    if (sticks.isEmpty) {
      return;
    }
    final body = footprint;
    currentStates.removeWhere((state) {
      final step = _step(state, _lookAhead);
      return step != Offset.zero &&
          sticks.any(
              (stick) => isInBlastReach(body.shift(step), stick.restingSpot));
    });
  }

  /// How far a step of [reach] going [state] takes the bot: nowhere for
  /// what isn't a move.
  static Offset _step(ObjectState state, double reach) => switch (state) {
        ObjectState.up => Offset(0, -reach),
        ObjectState.down => Offset(0, reach),
        ObjectState.left => Offset(-reach, 0),
        ObjectState.right => Offset(reach, 0),
        _ => Offset.zero,
      };

  /// Gets off the rails, up or down whichever way is nearer, as soon as a
  /// train whistles, and drops whatever it was doing. Returns whether it
  /// does.
  bool _clearRails() {
    final railroad = _railroad;
    if (railroad != null && railroad.threatens(footprint)) {
      _clearingRails = true;
      _dropDetour();
      final rails = railroad.band;
      currentStates
        ..clear()
        ..add(footprint.center.dy < rails.center.dy
            ? ObjectState.up
            : ObjectState.down);
      return true;
    }

    if (_clearingRails) {
      // Off them: thinks again at once about what to do.
      _clearingRails = false;
      currentStates.clear();
      _thinkAgainNow();
    }
    return false;
  }

  /// Stops going up or down once on the target's line, if its skill says
  /// so, rather than walking past it until the bot thinks again. It shoots
  /// when it next does.
  void _stopOnTargetLine() {
    final target = _target;
    if (_skill.stopsOnLine &&
        _detour == null &&
        target != null &&
        _hasOneLineWithTarget(target) &&
        currentStates.any([ObjectState.up, ObjectState.down].contains)) {
      currentStates
        ..remove(ObjectState.up)
        ..remove(ObjectState.down);
    }
  }

  /// Goes for the nearest enemy, but keeps the one it has unless another
  /// is clearly nearer.
  void _pickTarget() {
    double closestDistance = double.infinity;
    Player? closestPlayer;

    for (final player in _targets) {
      if (player == this || player.eliminated || !_sees(player)) continue;

      final distance = position.distanceTo(player.position);
      if (distance < closestDistance) {
        closestDistance = distance;
        closestPlayer = player;
      }
    }

    final target = _target;
    if (target == null ||
        target.eliminated ||
        (closestPlayer != null &&
            prefers(closestDistance,
                targetDistance: position.distanceTo(target.position)))) {
      // Where the last one went dark no longer matters.
      if (closestPlayer != null && closestPlayer != target) {
        _lastSeen = null;
      }
      _target = closestPlayer;
    }
  }

  /// Whether the bot sees [player]: always by day; at night only in the
  /// light, firing, or near.
  bool _sees(Player player) {
    final darkness = _darkness;
    return darkness == null ||
        darkness.reveals(player) ||
        position.distanceTo(player.position) < _nightSight;
  }

  /// In the dark, with nobody in sight: goes to where it last saw someone;
  /// there, or with no idea where anyone is, looks about, until it hears
  /// where the nearest enemy is and goes there.
  void _search() {
    var spot = _lastSeen;
    if (spot == null && _sinceLead >= _searchTime) {
      spot = _lastSeen = _nearestEnemy()?.position.clone();
    }
    if (spot == null || position.distanceTo(spot) < _searchReach) {
      if (spot != null) {
        _lastSeen = null;
        _sinceLead = 0;
      }
      _wanderRandomly();
      return;
    }
    _moveTowardsSpot(spot);
  }

  Player? _nearestEnemy() {
    Player? nearest;
    for (final player in _targets) {
      if (player != this &&
          !player.eliminated &&
          (nearest == null ||
              position.distanceTo(player.position) <
                  position.distanceTo(nearest.position))) {
        nearest = player;
      }
    }
    return nearest;
  }

  /// Sets off towards [spot]: across, and up or down onto its row.
  void _moveTowardsSpot(Vector2 spot) {
    if (_timeSinceDirectionChange < _directionCooldown) return;

    _timeToAction = _reaction;
    _timeSinceDirectionChange = 0;
    currentStates.clear();
    if ((spot.x - position.x).abs() > _searchReach / 2) {
      currentStates
          .add(spot.x > position.x ? ObjectState.right : ObjectState.left);
    }
    if ((spot.y - position.y).abs() > _acceptableDistanceY) {
      currentStates
          .add(spot.y > position.y ? ObjectState.down : ObjectState.up);
    }
  }

  void _checkAndTurnToTarget() {
    if (_target == null) return;

    final targetX = _target!.position.x;
    final botX = position.x;

    if ((targetX - botX).abs() < _turnThreshold) return;

    if (targetX < botX && isTurnRight()) return turnLeft();

    if (targetX > botX && isTurnLeft()) return turnRight();
  }

  void _chaseOrShoot() {
    final target = _target;
    if (target == null) return;

    final distance = position.distanceTo(target.position);
    if (distance < weapon.reach && _hasOneLineWithTarget(target)) {
      if (_isShotBlocked(target)) {
        _goRoundCover(target);
      } else {
        _stopAndShoot();
      }
    } else {
      _moveTowards(target);
    }
  }

  void _stopAndShoot() {
    currentStates.clear();
    if (gun.bullets > 0) {
      _timeToAction = shootingTime(weapon);
      currentStates.add(ObjectState.shoot);
    } else {
      _sidestep();
    }
  }

  /// Steps off the target's line, up or down, before it reloads: there it
  /// stands still for a while.
  void _sidestep() {
    _sidestepping = true;
    _sidestepTurned = false;
    _push = null;
    _obstacle = null;
    _detour = _random.nextBool() ? ObjectState.up : ObjectState.down;
    _detourLeft = _minSidestepTime +
        _random.nextDouble() * (_maxSidestepTime - _minSidestepTime);
    currentStates.add(_detour!);
  }

  void _reload() {
    _timeToAction = reloadingTime(weapon);
    currentStates
      ..clear()
      ..add(ObjectState.reload);
  }

  /// When to think again after setting off: as quick as its skill says, at
  /// this bot's pace, and a little late on top, never quite in step.
  double get _reaction =>
      _skill.reactionTime * _temper + _random.nextDouble() * _thinkJitter;

  void _moveTowards(Player target) {
    if (_timeSinceDirectionChange < _directionCooldown) return;

    _timeToAction = _reaction;
    _timeSinceDirectionChange = 0;

    currentStates.clear();

    if ((target.position.x - position.x).abs() > weapon.reach - _closeIn) {
      currentStates.add(_towardsAcross(target));
    }

    if (!_hasOneLineWithTarget(target)) {
      currentStates.add(
          target.position.y > position.y ? ObjectState.down : ObjectState.up);
    }
  }

  /// Walks at a [target] hiding behind cover or a friend. Bumping into
  /// them, the bot steps round.
  void _goRoundCover(Player target) {
    _timeToAction = _reaction;
    currentStates
      ..clear()
      ..add(_towardsAcross(target));
  }

  ObjectState _towardsAcross(Player target) =>
      target.position.x > position.x ? ObjectState.right : ObjectState.left;

  void _wanderRandomly() {
    _timeToAction = _reaction + _random.nextDouble() * _maxExtraReactionTime;
    currentStates
      ..clear()
      ..add(_movementActions[_random.nextInt(_movementActions.length)]);
  }

  bool _hasOneLineWithTarget(PositionComponent target) =>
      (target.position.y - position.y).abs() < _acceptableDistanceY;

  /// Whether a shot fired now would hit a friend before [target], any of
  /// a shotgun's pellets too, or its bullet would hit cover it can't break,
  /// such as a rail car. Cover it can break the bot shoots through.
  bool _isShotBlocked(Player target) {
    final from = Offset(position.x + size.x / 2, shotHeight);
    final to = target.body.center.dx;
    final line = Rect.fromLTRB(
      min(from.dx, to),
      shotHeight - Bullet.thickness / 2,
      max(from.dx, to),
      shotHeight + Bullet.thickness / 2,
    );
    final arena = parent?.children ?? const <Component>[];
    return arena.whereType<CommonObject>().any((prop) =>
            prop.asset.isCover &&
            !prop.asset.isBreakable &&
            prop.footprint.overlaps(line)) ||
        arena.whereType<RailCar>().any((car) => car.footprint.overlaps(line)) ||
        arena.whereType<Player>().any((other) =>
            other != this &&
            !other.eliminated &&
            !_targets.contains(other) &&
            shotCrosses(other.body, from, to, weapon.pellets));
  }

  /// Counts how long the bot has pushed without getting anywhere, and when
  /// it is too long, steps aside.
  void _watchForBeingStuck(double dt) {
    final pushing = currentStates.any(_movementActions.contains);
    if (!pushing || animation.isBlocked || pace > _stuckPace) {
      _stuckFor = 0;
      return;
    }

    _stuckFor += dt;
    if (_stuckFor >= _stuckTime) {
      _stuckFor = 0;
      _startDetour();
    }
  }

  void _startDetour() {
    // Off the line to reload, blocked both ways: it reloads where it is.
    if (_sidestepping && _sidestepTurned) {
      _endDetour();
      return;
    }
    _sidestepTurned = _sidestepping;

    final across = [ObjectState.left, ObjectState.right]
        .where(currentStates.contains)
        .firstOrNull;
    final along = [ObjectState.up, ObjectState.down]
        .where(currentStates.contains)
        .firstOrNull;
    final detour = _detour;

    if (detour != null) {
      // Stepping aside is blocked too, so the other way.
      currentStates.remove(detour);
      _detour = _opposite(detour);
      _detourLeft = _obstacle == null ? _wallDetourTime : _detourTime;
    } else if (across != null && along != null) {
      // Stuck in a corner: back away up or down.
      currentStates.remove(along);
      _push = across;
      _obstacle = null;
      _detour = _opposite(along);
      _detourLeft = _wallDetourTime;
    } else {
      final push = (across ?? along)!;
      _push = push;
      _obstacle = _obstacleAhead(push);
      _detour = detourAround(footprint, _obstacle,
          pushingAcross: across != null, random: _random);
      _detourLeft = _obstacle == null ? _wallDetourTime : _detourTime;
    }

    currentStates.add(_detour!);
  }

  void _endDetour() {
    currentStates.remove(_detour);
    final sidestepped = _sidestepping;
    _dropDetour();
    if (sidestepped) {
      _reload();
    } else {
      _thinkAgainNow();
    }
  }

  /// Gives up stepping aside or around whatever was in the way.
  void _dropDetour() {
    _detour = null;
    _push = null;
    _obstacle = null;
    _sidestepping = false;
    _sidestepTurned = false;
  }

  /// Thinks again at once about where to go.
  void _thinkAgainNow() {
    _timeToAction = 0;
    _timeSinceDirectionChange = _directionCooldown;
  }

  /// The footprint of what the bot pushes against going [push], or null
  /// when it is the arena's wall.
  Rect? _obstacleAhead(ObjectState push) {
    final ahead = footprint.shift(_step(push, 2));
    for (final other
        in parent?.children.whereType<Obstaclable>() ?? const <Obstaclable>[]) {
      if (other != this && other.footprint.overlaps(ahead)) {
        return other.footprint;
      }
    }
    return null;
  }

  static ObjectState _opposite(ObjectState state) => switch (state) {
        ObjectState.left => ObjectState.right,
        ObjectState.right => ObjectState.left,
        ObjectState.up => ObjectState.down,
        ObjectState.down => ObjectState.up,
        _ => state,
      };
}

/// A lit stick of dynamite a bot runs from, and which way: across and up
/// or down at once, straight away from it, picked as it sets off so it
/// doesn't turn back and forth on the way.
class _Flight {
  final Dynamite stick;
  Set<ObjectState> way;

  _Flight(this.stick, this.way);

  /// Whether the bot whose body is at [body] can stop running: the stick
  /// went off, or the bot is well clear of its blast.
  bool isOver(Rect body) =>
      !stick.isMounted ||
      stick.isRemoving ||
      !Bot.isInBlastReach(body, stick.restingSpot,
          room: Bot._dynamiteRoom + Bot._clearRoom);

  /// Runs the other way up or down, the same way across.
  void turnAlong() => way = {
        for (final state in way)
          state == ObjectState.up || state == ObjectState.down
              ? Bot._opposite(state)
              : state,
      };
}
