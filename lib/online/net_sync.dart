import 'dart:math';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/online/online_message.dart';

/// Reports a player this device drives to the others: its held states
/// whenever they change, its hit points whenever they do, and its position
/// a dozen times a second to correct drift.
class NetReporter extends Component {
  /// Positions per second. The channel is local-network fast; the limit
  /// only spares the messages, not the smoothness, as the far side simulates
  /// movement between them.
  static const _positionPeriod = 1 / 15;

  final Player _player;

  /// The player's roster id: the messages tag their player with it.
  final int _playerId;

  /// How an encoded message reaches the others: the session's send.
  final void Function(String encoded) _send;

  String _lastStates = '';
  double _sincePosition = _positionPeriod;

  NetReporter(this._player, this._playerId, this._send);

  @override
  void onMount() {
    _player.addDamageListener(_reportHp);
    super.onMount();
  }

  @override
  void onRemove() {
    _player.removeDamageListener(_reportHp);
    super.onRemove();
  }

  /// The owner alone counts the player's hits; it reports what they left.
  void _reportHp(int hp) => _send(OnlineMessage.encodeHp(_playerId, hp));

  @override
  void update(double dt) {
    final states = OnlineMessage.encodeStates(_playerId, _player.currentStates);
    if (states != _lastStates) {
      _lastStates = states;
      _send(states);
    }

    _sincePosition += dt;
    if (_sincePosition >= _positionPeriod) {
      _sincePosition = 0;
      _send(OnlineMessage.encodePosition(
          _playerId, _player.position.x, _player.position.y));
    }
  }
}

/// Drives a player of another device from its messages: it holds the states
/// they hold, and its place slides to where they say it is.
class NetDriver extends Component {
  /// Further off than this the figure snaps, closer it slides over: small
  /// drift shouldn't teleport anyone.
  static const _snapDistance = 40.0;

  /// How fast the figure slides to its synced place, in shares of the way
  /// per second.
  static const _catchUpRate = 12.0;

  final Player _player;
  Vector2? _knownPosition;

  NetDriver(this._player);

  void apply(OnlineMessage message) {
    switch (message) {
      case StatesMessage(:final states):
        // A death on the owner's screen is authoritative: the bullet paths
        // may have diverged just enough to miss here.
        if (states.contains(ObjectState.dead) && !_player.eliminated) {
          _player.syncHp(0);
        }
        _player.currentStates
          ..clear()
          ..addAll(states);
      case PositionMessage(:final x, :final y):
        _knownPosition = Vector2(x, y);
      case HpMessage(:final hp):
        _player.syncHp(hp);
      default:
    }
  }

  @override
  void update(double dt) {
    final known = _knownPosition;
    if (known == null) {
      return;
    }

    final offset = known - _player.position;
    if (offset.length > _snapDistance) {
      _player.position.setFrom(known);
    } else {
      _player.position.add(offset * min(1.0, _catchUpRate * dt));
    }
  }
}
