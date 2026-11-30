import 'dart:convert';

import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/match_setup.dart';

/// The messages online players trade over the data channels. All of them go
/// through the host: a guest's channel reaches the host alone, and the host
/// relays the gameplay messages to the other guests.
sealed class OnlineMessage {
  /// The rules this version of the game plays online by: only screens on
  /// the same one can connect, as the connection codes carry it (see
  /// OnlineCode). Raise it whenever a message, or the roster, comes to mean
  /// something else.
  static const protocol = 1;

  static const _type = 't';
  static const _snapshot = 'u';
  static const _shoot = 'f';
  static const _hp = 'h';
  static const _hello = 'hi';
  static const _roster = 'ro';
  static const _start = 'go';
  static const _rematch = 're';
  static const _spawn = 'sp';
  static const _wave = 'wv';

  /// States are sorted, so the same ones encode to the same bytes.
  static String encodeSnapshot(
          int player, double x, double y, Set<ObjectState> states) =>
      jsonEncode({
        _type: _snapshot,
        'i': player,
        'x': (x * 10).round() / 10,
        'y': (y * 10).round() / 10,
        'v': sortedStates(states),
      });

  static List<String> sortedStates(Set<ObjectState> states) =>
      [for (final state in states) state.name]..sort();

  /// [direction] is 1 flying right, -1 left; [seed] rolls how far the
  /// shot flies.
  static String encodeShoot(
          int player, double x, double y, double direction, int seed) =>
      jsonEncode({
        _type: _shoot,
        'i': player,
        'x': (x * 10).round() / 10,
        'y': (y * 10).round() / 10,
        'd': direction.round(),
        's': seed,
      });

  static String encodeHp(int player, int hp) =>
      jsonEncode({_type: _hp, 'i': player, 'v': hp});

  /// The host tells a freshly connected guest its peer id, so it knows
  /// which roster entry is its own.
  static String encodeHello(int peerId) =>
      jsonEncode({_type: _hello, 'v': peerId});

  /// The lobby setup, mode included: the host re-shares it on every edit.
  static String encodeRoster(MatchSetup setup) =>
      jsonEncode({_type: _roster, ...setup.toJson()});

  static String encodeStart(MatchSetup setup) =>
      jsonEncode({_type: _start, ...setup.toJson()});

  static String encodeRematch(int seed) =>
      jsonEncode({_type: _rematch, 'v': seed});

  /// The host brings a survival bandit in: [id] is its tag in the gameplay
  /// messages, past the roster ids.
  static String encodeSpawn(int id, Fighter fighter, double x, double y) =>
      jsonEncode({
        _type: _spawn,
        'i': id,
        'f': fighter.name,
        'x': (x * 10).round() / 10,
        'y': (y * 10).round() / 10,
      });

  /// The survival score: the wave being fought or announced, and the bandits
  /// down. A wave past the guest's own means a new one was announced.
  static String encodeWave(int wave, int kills) =>
      jsonEncode({_type: _wave, 'w': wave, 'k': kills});

  /// Unknown or broken messages decode to null and are ignored: a peer that
  /// fell behind a version shouldn't break the match.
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
        final seed = decoded['s'];
        return ShootMessage(
            player, x.toDouble(), y.toDouble(), direction.toDouble(),
            seed: seed is int ? seed : null);
      case _hp:
        final (player, hp) = (decoded['i'], decoded['v']);
        if (player is! int || hp is! int) return null;
        return HpMessage(player, hp);
      case _hello:
        final peerId = decoded['v'];
        if (peerId is! int) return null;
        return HelloMessage(peerId);
      case _roster:
        try {
          return RosterMessage(MatchSetup.fromJson(decoded));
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
      case _spawn:
        final (id, fighterName, x, y) =
            (decoded['i'], decoded['f'], decoded['x'], decoded['y']);
        if (id is! int || fighterName is! String || x is! num || y is! num) {
          return null;
        }
        final fighter = Fighter.values
            .where((fighter) => fighter.name == fighterName)
            .firstOrNull;
        if (fighter == null) return null;
        return SpawnMessage(id, fighter, x.toDouble(), y.toDouble());
      case _wave:
        final (wave, kills) = (decoded['w'], decoded['k']);
        if (wave is! int || kills is! int) return null;
        return WaveMessage(wave, kills);
    }
    return null;
  }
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

  /// Rolls how far the shot flies. None from a peer that sends none.
  final int? seed;
  ShootMessage(this.player, this.x, this.y, this.direction, {this.seed});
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
  final MatchSetup setup;
  RosterMessage(this.setup);
}

final class StartMessage extends OnlineMessage {
  final MatchSetup setup;
  StartMessage(this.setup);
}

final class RematchMessage extends OnlineMessage {
  final int seed;
  RematchMessage(this.seed);
}

final class SpawnMessage extends OnlineMessage {
  /// The bandit's tag in the gameplay messages, past the roster ids.
  final int id;
  final Fighter fighter;
  final double x;
  final double y;
  SpawnMessage(this.id, this.fighter, this.x, this.y);
}

final class WaveMessage extends OnlineMessage {
  /// The wave being fought or announced.
  final int wave;
  final int kills;
  WaveMessage(this.wave, this.kills);
}
