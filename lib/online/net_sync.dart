import 'package:flame/components.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/object/railroad.dart';
import 'package:simple_western/online/online_message.dart';

/// Reports a player this device drives to the others.
class NetReporter extends Component {
  /// Snapshots per second. The far side interpolates between them, so more
  /// would barely show.
  static const _snapshotPeriod = 1 / 20;

  final Player _player;

  /// The player's roster id: the messages tag their player with it.
  final int _playerId;

  final void Function(String encoded) _send;

  double _sinceSnapshot = _snapshotPeriod;

  NetReporter(this._player, this._playerId, this._send);

  @override
  void onMount() {
    _player.addDamageListener(_reportHp);
    // The survival's breather heals: the other screens' bars go back up too.
    _player.addHealListener(_reportHp);
    _player.onShot = _reportShot;
    _player.onThrow = _reportThrow;
    super.onMount();
  }

  @override
  void onRemove() {
    _player.removeDamageListener(_reportHp);
    _player.removeHealListener(_reportHp);
    _player.onShot = null;
    _player.onThrow = null;
    super.onRemove();
  }

  void _reportHp(int hp) => _send(OnlineMessage.encodeHp(_playerId, hp));

  void _reportShot(Vector2 muzzle, double direction, int seed) =>
      _send(OnlineMessage.encodeShoot(
          _playerId, muzzle.x, muzzle.y, direction, seed));

  void _reportThrow(Vector2 hand, Vector2 target) => _send(
      OnlineMessage.encodeThrow(_playerId, hand.x, hand.y, target.x, target.y));

  @override
  void update(double dt) {
    _sinceSnapshot += dt;
    if (_sinceSnapshot >= _snapshotPeriod) {
      _sinceSnapshot = 0;
      _send(OnlineMessage.encodeSnapshot(_playerId, _player.position.x,
          _player.position.y, _player.currentStates,
          sticks: _player.sticks));
    }
  }
}

/// A player's place at a moment on this screen's clock, for the
/// interpolation.
typedef _Snapshot = ({double t, double x, double y});

/// Drives a player of another device from its messages. The figure doesn't
/// walk here: its place interpolates between the owner's snapshots, drawn a
/// moment behind the newest one, and its states only play its animations.
class NetDriver extends Component {
  /// How far behind the newest snapshot the figure is drawn: the next one
  /// arrives by then, so the motion never has to guess ahead.
  static const _delay = .12;

  /// A jump this far isn't walked but snapped: a new round, a big desync.
  static const _snapDistance = 60.0;

  /// History kept for the interpolation, in seconds.
  static const _keep = 1.0;

  /// Below this speed, pixels a second, the interpolation's rounding would
  /// start the run animation.
  static const _runSpeed = 5.0;

  final Player _player;
  final List<_Snapshot> _snapshots = [];
  double _clock = 0;

  NetDriver(this._player);

  void apply(PlayerMessage message) {
    switch (message) {
      case SnapshotMessage(:final x, :final y, :final states, :final sticks):
        _player.syncSticks(sticks);
        // A death on the owner's screen is authoritative: the bullet paths
        // may have diverged just enough to miss here.
        if (states.contains(ObjectState.dead) && !_player.eliminated) {
          _player.syncHp(0);
        }
        _player.currentStates
          ..clear()
          ..addAll(states);
        _face(states);
        _push(x, y);
      case ShootMessage(:final x, :final y, :final direction, :final seed):
        _player.fireShot(Vector2(x, y), direction, seed: seed);
      // From where the owner's figure threw it, not where this one is
      // drawn a moment behind.
      case ThrowMessage(:final x, :final y, :final toX, :final toY):
        _player.throwDynamite(Vector2(x, y), Vector2(toX, toY));
      case HpMessage(:final hp):
        _player.syncHp(hp);
    }
  }

  @override
  void update(double dt) {
    _clock += dt;
    if (_snapshots.isEmpty) {
      return;
    }

    final renderT = _clock - _delay;
    final (older, newer) = _bracket(renderT);
    final span = newer.t - older.t;
    final share = span > 0 ? ((renderT - older.t) / span).clamp(0.0, 1.0) : 1.0;
    final at = Vector2(
      older.x + (newer.x - older.x) * share,
      older.y + (newer.y - older.y) * share,
    );

    final moved = at - _player.position;
    _player.position.setFrom(at);
    // The animation reads the pace for the run: the figure doesn't walk
    // here, so the interpolation says whether it's moving.
    _player.pace = dt > 0 && moved.length / dt > _runSpeed ? 1 : 0;
  }

  /// The two snapshots around [t], or the nearest edge one twice.
  (_Snapshot, _Snapshot) _bracket(double t) {
    if (_snapshots.length == 1 || t <= _snapshots.first.t) {
      return (_snapshots.first, _snapshots.first);
    }
    if (t >= _snapshots.last.t) {
      return (_snapshots.last, _snapshots.last);
    }
    for (var i = 0; i < _snapshots.length - 1; i++) {
      if (_snapshots[i].t <= t && _snapshots[i + 1].t >= t) {
        return (_snapshots[i], _snapshots[i + 1]);
      }
    }
    return (_snapshots.last, _snapshots.last);
  }

  /// The figure doesn't walk here, so it wouldn't turn on its own.
  void _face(Set<ObjectState> states) {
    if (states.contains(ObjectState.left)) {
      _player.turnLeft();
    } else if (states.contains(ObjectState.right)) {
      _player.turnRight();
    }
  }

  void _push(double x, double y) {
    final last = _snapshots.isEmpty ? null : _snapshots.last;
    if (last != null) {
      // Squared, so a snapshot twenty times a second costs no vector.
      final dx = x - last.x;
      final dy = y - last.y;
      if (dx * dx + dy * dy > _snapDistance * _snapDistance) {
        _snapshots.clear();
        _player.position.setValues(x, y);
      }
    }
    _snapshots.add((t: _clock, x: x, y: y));
    while (_snapshots.length > 1 && _snapshots.first.t < _clock - _keep) {
      _snapshots.removeAt(0);
    }
  }
}

/// On the host, tells the other screens where the arena's railroad clock
/// is now and then, so their trains run with the host's. An arena without
/// rails sends nothing.
class NetClock extends Component with ParentIsA<PositionComponent> {
  /// How often the clock goes out.
  static const _period = 1.0;

  final void Function(String encoded) _send;
  double _sinceSent = _period;

  NetClock(this._send);

  @override
  void update(double dt) {
    _sinceSent += dt;
    if (_sinceSent < _period) {
      return;
    }
    _sinceSent = 0;
    final railroad = parent.children.whereType<Railroad>().firstOrNull;
    if (railroad != null) {
      _send(OnlineMessage.encodeClock(railroad.clock));
    }
  }
}
