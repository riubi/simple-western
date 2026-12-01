import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/rooms.dart';

import 'lobby.dart';

@JS('swLobbySend')
external JSPromise<JSAny?> _jsSend(JSString secret, JSString text);

@JS('swLobbyWatch')
external JSNumber _jsWatch(JSString secret, JSFunction onText);

@JS('swLobbyUnwatch')
external void _jsUnwatch(JSNumber handle);

@JS('swRoomOpen')
external JSPromise<JSString> _jsOpen(
    JSString fields, JSFunction onMessage, JSFunction onGone);

@JS('swRoomUpdate')
external void _jsUpdate(JSString room, JSString fields);

@JS('swRoomClose')
external void _jsClose(JSString room);

@JS('swRoomList')
external JSPromise<JSString> _jsList(JSNumber protocol);

@JS('swRoomJoin')
external JSPromise<JSString> _jsJoin(JSString room, JSString hostKey);

@JS('swRoomSend')
external JSPromise<JSString> _jsSendToRoom(
    JSString room, JSString guest, JSString toHost, JSString text);

Lobby createLobby() => const _WebLobby();

String _text(Uint8List secret) => base64Url.encode(secret);

Uint8List _secret(String text) => base64Url.decode(base64Url.normalize(text));

String _fields(RoomInfo info) => jsonEncode({
      'p': OnlineMessage.protocol,
      'mode': info.mode,
      'players': info.players,
      'capacity': info.capacity,
    });

/// Talks to web/lobby.js, which seals what goes and polls the site.
class _WebLobby implements Lobby {
  const _WebLobby();

  @override
  Future<void> send(Uint8List secret, String text) =>
      _jsSend(_text(secret).toJS, text.toJS).toDart.then((_) {});

  @override
  void Function() watch(Uint8List secret, void Function(String text) onText) {
    final handle = _jsWatch(
        _text(secret).toJS, ((JSString text) => onText(text.toDart)).toJS);
    return () => _jsUnwatch(handle);
  }

  @override
  Future<HostedRoom> openRoom(
    RoomInfo info, {
    required void Function(String guest, String text, Uint8List reply)
        onMessage,
    required VoidCallback onGone,
  }) async {
    final id = await _jsOpen(
      _fields(info).toJS,
      ((JSString guest, JSString text, JSString reply) =>
          onMessage(guest.toDart, text.toDart, _secret(reply.toDart))).toJS,
      onGone.toJS,
    ).toDart;
    return _WebHostedRoom(id.toDart);
  }

  @override
  Future<List<RoomListing>> listRooms() async {
    final json =
        jsonDecode((await _jsList(OnlineMessage.protocol.toJS).toDart).toDart)
            as List<dynamic>;
    return json.map(RoomListing.fromJson).nonNulls.toList();
  }

  @override
  Future<RoomTicket> joinRoom(RoomListing room) async {
    final json = jsonDecode(
            (await _jsJoin(room.id.toJS, room.hostKey.toJS).toDart).toDart)
        as Map<String, dynamic>;
    return RoomTicket(
      guest: json['guest'] as String,
      toHost: _secret(json['toHost'] as String),
      toGuest: _secret(json['toGuest'] as String),
    );
  }

  @override
  Future<void> sendToRoom(
      RoomListing room, RoomTicket ticket, String text) async {
    final sent = await _jsSendToRoom(room.id.toJS, ticket.guest.toJS,
            _text(ticket.toHost).toJS, text.toJS)
        .toDart;
    switch (sent.toDart) {
      case 'gone':
        throw const RoomGone();
      case 'busy':
        throw const RoomBusy();
    }
  }
}

class _WebHostedRoom extends HostedRoom {
  @override
  final String id;

  _WebHostedRoom(this.id);

  @override
  void update(RoomInfo info) => _jsUpdate(id.toJS, _fields(info).toJS);

  @override
  void close() => _jsClose(id.toJS);
}
