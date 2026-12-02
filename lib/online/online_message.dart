import 'dart:convert';

import 'package:simple_western/behavioral/object_state.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/config/weapon.dart';
import 'package:simple_western/online/match_setup.dart';

/// The messages online players trade over the data channels. All of them go
/// through the host: a guest's channel reaches the host alone, and the host
/// relays the gameplay messages to the other guests.
sealed class OnlineMessage {
  /// The rules this version of the game plays online by: only screens on
  /// the same one can connect, as the connection codes carry it (see
  /// OnlineCode). Raise it whenever a message, or the roster, comes to mean
  /// something else, or a stick of dynamite goes off otherwise.
  static const protocol = 5;

  static const _type = 't';
  static const _snapshot = 'u';
  static const _shoot = 'f';
  static const _throw = 'th';
  static const _hp = 'h';
  static const _hello = 'hi';
  static const _roster = 'ro';
  static const _start = 'go';
  static const _rematch = 're';
  static const _rematchRequest = 'rq';
  static const _spawn = 'sp';
  static const _wave = 'wv';
  static const _clock = 'ck';

  /// [value] to a tenth: as close as a figure is drawn, and short.
  static double _tenth(double value) => (value * 10).round() / 10;

  /// States are sorted, so the same ones encode to the same bytes. [sticks]
  /// are the sticks of dynamite the player has left.
  static String encodeSnapshot(
          int player, double x, double y, Set<ObjectState> states,
          {int sticks = 0}) =>
      jsonEncode({
        _type: _snapshot,
        'i': player,
        'x': _tenth(x),
        'y': _tenth(y),
        'v': sortedStates(states),
        'k': sticks,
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
        'x': _tenth(x),
        'y': _tenth(y),
        'd': direction.round(),
        's': seed,
      });

  /// A stick of dynamite leaves the hand at [x], [y] and comes down at
  /// [toX], [toY] on the ground.
  static String encodeThrow(
          int player, double x, double y, double toX, double toY) =>
      jsonEncode({
        _type: _throw,
        'i': player,
        'x': _tenth(x),
        'y': _tenth(y),
        'tx': _tenth(toX),
        'ty': _tenth(toY),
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

  /// A guest asks the host for a rematch.
  /// A guest asks for a round after the one [seed] laid out: a request
  /// that comes once that round is over already is for nothing.
  static String encodeRematchRequest(int seed) =>
      jsonEncode({_type: _rematchRequest, 'v': seed});

  /// The host brings a survival bandit in: [id] is its tag in the gameplay
  /// messages, past the roster ids. It looks like [fighter], carries
  /// [weapon] and has [hp] at full health; a gang's boss says the [phrase]
  /// of its own as it comes in.
  static String encodeSpawn(int id, Fighter fighter, double x, double y,
          {required Weapon weapon, required int hp, int? phrase}) =>
      jsonEncode({
        _type: _spawn,
        'i': id,
        'f': fighter.name,
        'x': _tenth(x),
        'y': _tenth(y),
        'w': weapon.name,
        'h': hp,
        if (phrase != null) 'p': phrase,
      });

  /// The survival score: the wave being fought or announced, and the bandits
  /// down. A wave past the guest's own means a new one was announced.
  static String encodeWave(int wave, int kills) =>
      jsonEncode({_type: _wave, 'w': wave, 'k': kills});

  /// The host's railroad clock, in seconds, to a thousandth.
  static String encodeClock(double time) =>
      jsonEncode({_type: _clock, 'c': (time * 1000).round() / 1000});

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
        final (player, x, y, values, sticks) = (
          decoded['i'],
          decoded['x'],
          decoded['y'],
          decoded['v'],
          decoded['k']
        );
        if (player is! int ||
            x is! num ||
            y is! num ||
            values is! List ||
            sticks is! int) {
          return null;
        }
        final states = <ObjectState>{};
        for (final value in values) {
          for (final state in ObjectState.values) {
            if (state.name == value) states.add(state);
          }
        }
        return SnapshotMessage(player, x.toDouble(), y.toDouble(), states,
            sticks: sticks);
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
      case _throw:
        final (player, x, y, toX, toY) = (
          decoded['i'],
          decoded['x'],
          decoded['y'],
          decoded['tx'],
          decoded['ty'],
        );
        if (player is! int ||
            x is! num ||
            y is! num ||
            toX is! num ||
            toY is! num) {
          return null;
        }
        return ThrowMessage(
            player, x.toDouble(), y.toDouble(), toX.toDouble(), toY.toDouble());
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
      case _rematchRequest:
        final seed = decoded['v'];
        if (seed is! int) return null;
        return RematchRequestMessage(seed);
      case _spawn:
        final (id, fighterName, x, y) =
            (decoded['i'], decoded['f'], decoded['x'], decoded['y']);
        final (weaponName, hp, phrase) =
            (decoded['w'], decoded['h'], decoded['p']);
        if (id is! int ||
            fighterName is! String ||
            x is! num ||
            y is! num ||
            weaponName is! String ||
            hp is! int ||
            (phrase != null && phrase is! int)) {
          return null;
        }
        final fighter = Fighter.values.asNameMap()[fighterName];
        final weapon = Weapon.values.asNameMap()[weaponName];
        if (fighter == null || weapon == null) return null;
        return SpawnMessage(id, fighter, x.toDouble(), y.toDouble(),
            weapon: weapon, hp: hp, phrase: phrase as int?);
      case _wave:
        final (wave, kills) = (decoded['w'], decoded['k']);
        if (wave is! int || kills is! int) return null;
        return WaveMessage(wave, kills);
      case _clock:
        final time = decoded['c'];
        if (time is! num) return null;
        return ClockMessage(time.toDouble());
    }
    return null;
  }
}

/// What a player's figure does, which every screen plays out: the host
/// relays it to the other guests, and each screen hands it to whatever
/// drives that figure there.
sealed class PlayerMessage extends OnlineMessage {
  /// Whose figure it is.
  int get player;
}

final class SnapshotMessage extends PlayerMessage {
  @override
  final int player;
  final double x;
  final double y;
  final Set<ObjectState> states;

  /// The sticks of dynamite the player has left.
  final int sticks;
  SnapshotMessage(this.player, this.x, this.y, this.states,
      {required this.sticks});
}

final class ShootMessage extends PlayerMessage {
  @override
  final int player;
  final double x;
  final double y;

  /// 1 flying right, -1 left.
  final double direction;

  /// Rolls how far the shot flies. None from a peer that sends none.
  final int? seed;
  ShootMessage(this.player, this.x, this.y, this.direction, {this.seed});
}

final class ThrowMessage extends PlayerMessage {
  @override
  final int player;

  /// Where the stick leaves the hand.
  final double x;
  final double y;

  /// Where it comes down on the ground.
  final double toX;
  final double toY;
  ThrowMessage(this.player, this.x, this.y, this.toX, this.toY);
}

final class HpMessage extends PlayerMessage {
  @override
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

final class RematchRequestMessage extends OnlineMessage {
  /// The seed of the round the guest wants to leave.
  final int seed;
  RematchRequestMessage(this.seed);
}

final class SpawnMessage extends OnlineMessage {
  /// The bandit's tag in the gameplay messages, past the roster ids.
  final int id;
  final Fighter fighter;
  final double x;
  final double y;
  final Weapon weapon;

  /// Hit points at full health.
  final int hp;

  /// The boss's phrase as it comes in; null for any other bandit.
  final int? phrase;

  SpawnMessage(this.id, this.fighter, this.x, this.y,
      {required this.weapon, required this.hp, this.phrase});

  bool get isBoss => phrase != null;
}

final class WaveMessage extends OnlineMessage {
  /// The wave being fought or announced.
  final int wave;
  final int kills;
  WaveMessage(this.wave, this.kills);
}

/// The host's railroad clock: the other screens set theirs to it, so the
/// trains run alike everywhere.
final class ClockMessage extends OnlineMessage {
  final double time;
  ClockMessage(this.time);
}
