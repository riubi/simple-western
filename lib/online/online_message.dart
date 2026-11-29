import 'dart:convert';

import 'package:simple_western/behavioral/object_state.dart';

/// The messages two online players trade over the data channel. Both sides
/// run the same simulation; the messages keep the remote player's input and
/// place on each screen.
sealed class OnlineMessage {
  static const _type = 't';
  static const _states = 's';
  static const _position = 'p';
  static const _hp = 'h';

  /// The states the other player holds: the same set the keyboard, the
  /// touch controls and the bots write. Sorted, so the same states encode
  /// to the same message and resends are easy to skip.
  static String encodeStates(Set<ObjectState> states) => jsonEncode({
        _type: _states,
        'v': sortedStates(states),
      });

  /// The state names, in a stable order.
  static List<String> sortedStates(Set<ObjectState> states) =>
      [for (final state in states) state.name]..sort();

  /// Where the other player really is, to correct the local simulation's
  /// drift. Sent a dozen times a second.
  static String encodePosition(double x, double y) => jsonEncode({
        _type: _position,
        'x': (x * 10).round() / 10,
        'y': (y * 10).round() / 10,
      });

  /// The owner's hit points for its player. A player is damaged only on
  /// its owner's screen; the owner reports the result here.
  static String encodeHp(int hp) => jsonEncode({_type: _hp, 'v': hp});

  /// Reads a message. Unknown or broken ones decode to null and are
  /// ignored: a peer that fell behind a version shouldn't break the match.
  static OnlineMessage? decode(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, dynamic>) {
      return null;
    }

    switch (decoded[_type]) {
      case _states:
        final values = decoded['v'];
        if (values is! List) return null;
        final states = <ObjectState>{};
        for (final value in values) {
          for (final state in ObjectState.values) {
            if (state.name == value) states.add(state);
          }
        }
        return StatesMessage(states);
      case _position:
        final (x, y) = (decoded['x'], decoded['y']);
        if (x is! num || y is! num) return null;
        return PositionMessage(x.toDouble(), y.toDouble());
      case _hp:
        final hp = decoded['v'];
        if (hp is! int) return null;
        return HpMessage(hp);
    }
    return null;
  }
}

final class StatesMessage extends OnlineMessage {
  final Set<ObjectState> states;
  StatesMessage(this.states);
}

final class PositionMessage extends OnlineMessage {
  final double x;
  final double y;
  PositionMessage(this.x, this.y);
}

final class HpMessage extends OnlineMessage {
  final int hp;
  HpMessage(this.hp);
}
