import 'package:flutter/foundation.dart';
import 'package:simple_western/online/rooms.dart';

import 'lobby.dart';

/// No lobby outside the browser: the codes go by hand.
Lobby createLobby() => const _NoLobby();

class _NoLobby implements Lobby {
  const _NoLobby();

  static Future<T> _none<T>() =>
      Future.error(UnsupportedError('No lobby outside the browser'));

  @override
  Future<void> send(Uint8List secret, String text) => _none();

  @override
  void Function() watch(Uint8List secret, void Function(String text) onText) =>
      () {};

  @override
  Future<HostedRoom> openRoom(
    RoomInfo info, {
    required void Function(String guest, String text, Uint8List reply)
        onMessage,
    required VoidCallback onGone,
  }) =>
      _none();

  @override
  Future<List<RoomListing>> listRooms() => _none();

  @override
  Future<RoomTicket> joinRoom(RoomListing room) => _none();

  @override
  Future<void> sendToRoom(RoomListing room, RoomTicket ticket, String text) =>
      _none();
}
