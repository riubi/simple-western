import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:simple_western/online/rooms.dart';

import 'lobby_stub.dart' if (dart.library.js_util) 'lobby_web.dart';

/// The game's own site, where the online lobby's messages wait
/// (web/lobby.php), sealed by the browsers (web/lobby.js) so the site sees
/// ciphertext only:
///
/// - a mailbox, made from a secret an invite carries: a guest's answer to
///   an invite link waits there for the host, and so does a host's reply
///   to a knock on its room;
/// - the open rooms: a host lists its game, and guests who pick it from
///   the list knock with the host's room code.
///
/// A shortcut, not a must: a site without the lobby, a page without
/// WebCrypto, or a build outside the browser leave the players to swap the
/// codes by hand.
abstract class Lobby {
  factory Lobby() => createLobby();

  static const secretLength = 16;

  static Uint8List newSecret() {
    final random = Random.secure();
    return Uint8List.fromList(
        List.generate(secretLength, (_) => random.nextInt(256)));
  }

  /// Completes once [text] waits in the mailbox of [secret]; fails if it
  /// didn't get there.
  Future<void> send(Uint8List secret, String text);

  /// Hands every new message of the mailbox of [secret] to [onText], until
  /// the returned function stops it.
  void Function() watch(Uint8List secret, void Function(String text) onText);

  /// Lists a room. What a guest sends it goes to [onMessage], with the
  /// guest's key and the mailbox secret the reply goes under; a room the
  /// site dropped, as one whose host slept past its time, ends with
  /// [onGone].
  Future<HostedRoom> openRoom(
    RoomInfo info, {
    required void Function(String guest, String text, Uint8List reply)
        onMessage,
    required VoidCallback onGone,
  });

  /// The rooms open now, of this version of the game.
  Future<List<RoomListing>> listRooms();

  /// A guest's try at [room]: keys of its own, fresh for every try.
  Future<RoomTicket> joinRoom(RoomListing room);

  /// Sends [room]'s host [text] on [ticket]. Throws [RoomGone] for a room
  /// that has closed, and [RoomBusy] for one that takes no more for now.
  Future<void> sendToRoom(RoomListing room, RoomTicket ticket, String text);
}
