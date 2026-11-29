import 'dart:math';

import 'package:flame/components.dart';
import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/entity/player.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/peer_transport.dart';

/// Reports the local player to the other end: its held states whenever they
/// change, and its position a dozen times a second to correct drift.
class NetReporter extends Component {
  /// Positions per second. The channel is local-network fast; the limit
  /// only spares the messages, not the smoothness, as the far side simulates
  /// movement between them.
  static const _positionPeriod = 1 / 15;

  final Player _player;
  final PeerTransport _transport;

  String _lastStates = '';
  double _sincePosition = _positionPeriod;

  NetReporter(this._player, this._transport);

  @override
  void update(double dt) {
    final states = OnlineMessage.encodeStates(_player.currentStates);
    if (states != _lastStates) {
      _lastStates = states;
      _transport.send(states);
    }

    _sincePosition += dt;
    if (_sincePosition >= _positionPeriod) {
      _sincePosition = 0;
      _transport.send(
          OnlineMessage.encodePosition(_player.position.x, _player.position.y));
    }
  }
}

/// Drives the other player's figure from its messages: it holds the states
/// they hold, and its place slides to where they say they are.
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
          _player.damage(_player.hp);
        }
        _player.currentStates
          ..clear()
          ..addAll(states);
      case PositionMessage(:final x, :final y):
        _knownPosition = Vector2(x, y);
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
