import 'dart:convert';

import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/online/match_setup.dart';

/// The messages online players trade over the data channels. All of them go
/// through the host: a guest's channel reaches the host alone, and the host
/// relays the gameplay messages to the other guests.
sealed class OnlineMessage {
  static const _type = 't';
  static const _snapshot = 'u';
  static const _shoot = 'f';
  static const _hp = 'h';
  static const _hello = 'hi';
  static const _roster = 'ro';
  static const _start = 'go';
  static const _rematch = 're';

  /// A player's place and held states, packed together so they never apply
  /// apart. Sent twenty times a second; the far side interpolates between
  /// the snapshots. The states are sorted, so the same ones encode to the
  /// same message.
  static String encodeSnapshot(
          int player, double x, double y, Set<ObjectState> states) =>
      jsonEncode({
        _type: _snapshot,
        'i': player,
        'x': (x * 10).round() / 10,
        'y': (y * 10).round() / 10,
        'v': sortedStates(states),
      });

  /// The state names, in a stable order.
  static List<String> sortedStates(Set<ObjectState> states) =>
      [for (final state in states) state.name]..sort();

  /// A bullet leaving the muzzle at (x, y), flying in [direction] (1 right,
  /// -1 left). The owner reports where the bullet really left, so every
  /// screen flies the same one rather than re-guessing it from the lagged
  /// figure.
  static String encodeShoot(int player, double x, double y, double direction) =>
      jsonEncode({
        _type: _shoot,
        'i': player,
        'x': (x * 10).round() / 10,
        'y': (y * 10).round() / 10,
        'd': direction.round(),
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
      case _snapshot:
        final (player, x, y, values) =
            (decoded['i'], decoded['x'], decoded['y'], decoded['v']);
        if (player is! int || x is! num || y is! num || values is! List) {
          return null;
        }
        final states = <ObjectState>{};
        for (final value in values) {
          for (final state in ObjectState.values) {
            if (state.name == value) states.add(state);
          }
        }
        return SnapshotMessage(player, x.toDouble(), y.toDouble(), states);
      case _shoot:
        final (player, x, y, direction) =
            (decoded['i'], decoded['x'], decoded['y'], decoded['d']);
        if (player is! int || x is! num || y is! num || direction is! int) {
          return null;
        }
        return ShootMessage(
            player, x.toDouble(), y.toDouble(), direction.toDouble());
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

final class SnapshotMessage extends OnlineMessage {
  final int player;
  final double x;
  final double y;
  final Set<ObjectState> states;
  SnapshotMessage(this.player, this.x, this.y, this.states);
}

final class ShootMessage extends OnlineMessage {
  final int player;
  final double x;
  final double y;

  /// 1 flying right, -1 left.
  final double direction;
  ShootMessage(this.player, this.x, this.y, this.direction);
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
