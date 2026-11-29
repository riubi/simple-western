import 'dart:convert';

import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/online/match_setup.dart';

/// The messages online players trade over the data channels. All of them go
/// through the host: a guest's channel reaches the host alone, and the host
/// relays the gameplay messages to the other guests.
sealed class OnlineMessage {
  static const _type = 't';
  static const _states = 's';
  static const _position = 'p';
  static const _hp = 'h';
  static const _hello = 'hi';
  static const _roster = 'ro';
  static const _start = 'go';
  static const _rematch = 're';

  /// The states a player holds: the same set the keyboard, the touch
  /// controls and the bots write. Sorted, so the same states encode to the
  /// same message and resends are easy to skip.
  static String encodeStates(int player, Set<ObjectState> states) =>
      jsonEncode({
        _type: _states,
        'i': player,
        'v': sortedStates(states),
      });

  /// The state names, in a stable order.
  static List<String> sortedStates(Set<ObjectState> states) =>
      [for (final state in states) state.name]..sort();

  /// Where a player really is, to correct the local simulation's drift.
  /// Sent a dozen times a second.
  static String encodePosition(int player, double x, double y) => jsonEncode({
        _type: _position,
        'i': player,
        'x': (x * 10).round() / 10,
        'y': (y * 10).round() / 10,
      });

  /// The owner's hit points for its player. A player is damaged only on its
  /// owner's screen; the owner reports the result here.
  static String encodeHp(int player, int hp) =>
      jsonEncode({_type: _hp, 'i': player, 'v': hp});

  /// The host tells a freshly connected guest its peer id, so it knows
  /// which roster entry is its own.
  static String encodeHello(int peerId) =>
      jsonEncode({_type: _hello, 'v': peerId});

  /// The roster as the host edits it in the lobby, so the guests watch it
  /// fill up.
  static String encodeRoster(List<RosterEntry> roster) => jsonEncode({
        _type: _roster,
        'v': [for (final entry in roster) entry.toJson()],
      });

  /// The host starts the match: the setup everyone builds it from.
  static String encodeStart(MatchSetup setup) =>
      jsonEncode({_type: _start, ...setup.toJson()});

  /// The host starts another round with the same roster on a fresh arena.
  static String encodeRematch(int seed) =>
      jsonEncode({_type: _rematch, 'v': seed});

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
        final player = decoded['i'];
        final values = decoded['v'];
        if (player is! int || values is! List) return null;
        final states = <ObjectState>{};
        for (final value in values) {
          for (final state in ObjectState.values) {
            if (state.name == value) states.add(state);
          }
        }
        return StatesMessage(player, states);
      case _position:
        final (player, x, y) = (decoded['i'], decoded['x'], decoded['y']);
        if (player is! int || x is! num || y is! num) return null;
        return PositionMessage(player, x.toDouble(), y.toDouble());
      case _hp:
        final (player, hp) = (decoded['i'], decoded['v']);
        if (player is! int || hp is! int) return null;
        return HpMessage(player, hp);
      case _hello:
        final peerId = decoded['v'];
        if (peerId is! int) return null;
        return HelloMessage(peerId);
      case _roster:
        final entries = decoded['v'];
        if (entries is! List) return null;
        try {
          return RosterMessage(_readRoster(entries));
        } on Object {
          return null;
        }
      case _start:
        try {
          return StartMessage(MatchSetup.fromJson(decoded));
        } on Object {
          return null;
        }
      case _rematch:
        final seed = decoded['v'];
        if (seed is! int) return null;
        return RematchMessage(seed);
    }
    return null;
  }

  static List<RosterEntry> _readRoster(List<dynamic> entries) => [
        for (final entry in entries)
          if (entry is Map) RosterEntry.fromJson(entry.cast<String, dynamic>()),
      ];
}

final class StatesMessage extends OnlineMessage {
  final int player;
  final Set<ObjectState> states;
  StatesMessage(this.player, this.states);
}

final class PositionMessage extends OnlineMessage {
  final int player;
  final double x;
  final double y;
  PositionMessage(this.player, this.x, this.y);
}

final class HpMessage extends OnlineMessage {
  final int player;
  final int hp;
  HpMessage(this.player, this.hp);
}

final class HelloMessage extends OnlineMessage {
  final int peerId;
  HelloMessage(this.peerId);
}

final class RosterMessage extends OnlineMessage {
  final List<RosterEntry> roster;
  RosterMessage(this.roster);
}

final class StartMessage extends OnlineMessage {
  final MatchSetup setup;
  StartMessage(this.setup);
}

final class RematchMessage extends OnlineMessage {
  final int seed;
  RematchMessage(this.seed);
}
