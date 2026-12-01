import 'dart:math';
import 'dart:typed_data';

import 'package:simple_western/online/match_setup.dart';

// The open rooms of the online lobby (see Lobby): what a listing says,
// the codes and what the host and its guests tell each other.

/// The host's own listed room.
abstract class HostedRoom {
  String get id;

  /// What the players call a room: the start of its id.
  String get tag => RoomListing.tagOf(id);

  void update(RoomInfo info);

  /// Takes the room off the list.
  void close();
}

/// What a listing says about a room: no free text, so nothing to moderate.
class RoomInfo {
  final bool survival;
  final int players;
  final int capacity;

  const RoomInfo(
      {required this.survival, required this.players, required this.capacity});

  /// The seats are the arena's: a survival's one team, or a duel's two,
  /// the bots taking theirs.
  factory RoomInfo.of(MatchSetup setup) => RoomInfo(
        survival: setup.survival,
        players: setup.roster.length,
        capacity:
            setup.survival ? MatchSetup.maxPerTeam : 2 * MatchSetup.maxPerTeam,
      );

  String get mode => survival ? 'survival' : 'duel';

  @override
  bool operator ==(Object other) =>
      other is RoomInfo &&
      other.survival == survival &&
      other.players == players &&
      other.capacity == capacity;

  @override
  int get hashCode => Object.hash(survival, players, capacity);
}

/// An open room as the list shows it.
class RoomListing {
  static final _id = RegExp(r'^[0-9a-f]{16}$');
  static final _key = RegExp(r'^[A-Za-z0-9_-]{87}$');
  static const _maxSeats = 16;

  final String id;
  final RoomInfo info;

  /// The host's public key the knocks are sealed to.
  final String hostKey;

  const RoomListing(
      {required this.id, required this.info, required this.hostKey});

  /// A listing as the site sends it, or null for one that is not.
  static RoomListing? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      return null;
    }
    final id = json['id'];
    final mode = json['mode'];
    final players = json['players'];
    final capacity = json['capacity'];
    final key = json['key'];
    if (id is! String ||
        !_id.hasMatch(id) ||
        (mode != 'duel' && mode != 'survival') ||
        capacity is! int ||
        capacity < 1 ||
        capacity > _maxSeats ||
        players is! int ||
        players < 0 ||
        players > capacity ||
        key is! String ||
        !_key.hasMatch(key)) {
      return null;
    }
    return RoomListing(
      id: id,
      info: RoomInfo(
          survival: mode == 'survival', players: players, capacity: capacity),
      hostKey: key,
    );
  }

  String get tag => tagOf(id);

  /// Long enough that nobody opens rooms until one wears another's tag, to
  /// catch the code meant for it.
  static String tagOf(String id) => id.substring(0, 8).toUpperCase();
}

/// A guest's try at a room: its public key, the secret of what it sends
/// the host, and the mailbox secret the host's replies come under.
class RoomTicket {
  final String guest;
  final Uint8List toHost;
  final Uint8List toGuest;

  const RoomTicket(
      {required this.guest, required this.toHost, required this.toGuest});
}

/// The room closed before a guest got there.
class RoomGone implements Exception {
  const RoomGone();
}

/// The room takes no more for now: too much came to it lately.
class RoomBusy implements Exception {
  const RoomBusy();
}

/// The codes a host gives out for its room: six of Crockford's base32
/// letters and digits, which leave out I, L, O and U. That is 30 bits, and
/// the site lets a room have a few dozen knocks in ten minutes.
class RoomCode {
  static const length = 6;
  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  static String generate([Random? random]) {
    final source = random ?? Random.secure();
    return String.fromCharCodes(List.generate(
        length, (_) => _alphabet.codeUnitAt(source.nextInt(_alphabet.length))));
  }

  /// What a guest typed, the way the host's code reads: capitals, without
  /// spaces and dashes, and the letters that look like digits as the digits.
  static String normalize(String text) => text
      .toUpperCase()
      .replaceAll(RegExp('[^0-9A-Z]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');

  /// As the host's screen shows it: two halves.
  static String format(String code) =>
      '${code.substring(0, 3)}-${code.substring(3)}';
}

/// What a room's guest and its host tell each other, sealed: the guest
/// knocks with the code and later answers the host's offer; the host
/// offers, or turns the guest away.
sealed class RoomNote {
  static const _knock = 'knock:';
  static const _answer = 'answer:';
  static const _offer = 'offer:';
  static const wrongCode = 'no:code';
  static const full = 'no:full';

  const RoomNote();

  static String knock(String code) => '$_knock$code';

  static String answer(String code) => '$_answer$code';

  static String offer(String code) => '$_offer$code';

  /// Null for a note this game doesn't know.
  static RoomNote? decode(String text) {
    for (final (prefix, note) in [
      (_knock, Knock.new),
      (_answer, Answer.new),
      (_offer, Offer.new),
    ]) {
      if (text.startsWith(prefix)) {
        return note(text.substring(prefix.length));
      }
    }
    return switch (text) {
      wrongCode => const WrongCode(),
      full => const Full(),
      _ => null,
    };
  }
}

/// The guest's room code.
final class Knock extends RoomNote {
  final String code;

  const Knock(this.code);
}

/// The guest's answer code to the host's offer.
final class Answer extends RoomNote {
  final String code;

  const Answer(this.code);
}

/// Come in: the host's invite code.
final class Offer extends RoomNote {
  final String code;

  const Offer(this.code);
}

final class WrongCode extends RoomNote {
  const WrongCode();
}

final class Full extends RoomNote {
  const Full();
}
