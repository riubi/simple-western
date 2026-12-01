import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:simple_western/online/host_transport.dart';
import 'package:simple_western/online/lobby.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/rooms.dart';

/// The host's side of a room: lists the game, checks the code each knock
/// brings (the site never sees it), invites the guests who bring the right
/// one, and keeps track of them until their channel opens.
class RoomDoor {
  /// A guest who knocked with the right code gets this long to come in.
  static const guestTimeout = Duration(seconds: 60);

  final Lobby _lobby;
  final HostTransport _transport;
  final int Function() _nextPeerId;

  /// The seats the lobby has now.
  final RoomInfo Function() _seats;

  /// Something the lobby shows of the door changed.
  final VoidCallback _onChange;

  /// The site dropped the room.
  final VoidCallback _onGone;

  HostedRoom? _room;
  String? _code;
  bool _opening = false;

  /// What the list says about the room, so only a change goes out.
  RoomInfo? _listed;

  /// The guests on their way in, by key.
  final Map<String, _Coming> _coming = {};

  RoomDoor({
    required Lobby lobby,
    required HostTransport transport,
    required int Function() nextPeerId,
    required RoomInfo Function() seats,
    required VoidCallback onChange,
    required VoidCallback onGone,
  })  : _lobby = lobby,
        _transport = transport,
        _nextPeerId = nextPeerId,
        _seats = seats,
        _onChange = onChange,
        _onGone = onGone;

  HostedRoom? get room => _room;

  /// The code a guest comes in with, once the room is listed.
  String? get code => _room == null ? null : _code;

  bool get opening => _opening;

  bool get hasGuestsComing => _coming.isNotEmpty;

  /// Throws where the site has no lobby.
  Future<void> open() async {
    final code = RoomCode.generate();
    _code = code;
    _opening = true;
    _onChange();
    try {
      final seats = _seats();
      final room =
          await _lobby.openRoom(seats, onMessage: _onMessage, onGone: _gone);
      // Closed while it opened.
      if (_code != code) {
        room.close();
        return;
      }
      _room = room;
      _listed = seats;
      seatsChanged();
    } catch (_) {
      if (_code == code) {
        _code = null;
      }
      rethrow;
    } finally {
      _opening = false;
      _onChange();
    }
  }

  /// Takes the room off the list, and lets go of the guests still coming.
  void close() {
    _room?.close();
    _room = null;
    _code = null;
    _listed = null;
    _opening = false;
    for (final guest in _coming.values) {
      guest.timeout.cancel();
      _transport.closePeer(guest.peerId);
    }
    _coming.clear();
  }

  /// Puts the lobby's seats on the list, where they changed.
  void seatsChanged() {
    final room = _room;
    final seats = _seats();
    if (room != null && seats != _listed) {
      _listed = seats;
      room.update(seats);
    }
  }

  bool isComing(int peerId) =>
      _coming.values.any((guest) => guest.peerId == peerId);

  /// The coming guest's channel opened: it is in.
  void arrived(int peerId) => _forget(peerId, closing: false);

  /// The coming guest didn't come in: it goes quietly, the room stays.
  void lost(int peerId) => _forget(peerId, closing: true);

  void _forget(int peerId, {required bool closing}) {
    for (final MapEntry(:key, :value) in _coming.entries) {
      if (value.peerId == peerId) {
        _coming.remove(key);
        value.timeout.cancel();
        if (closing) {
          _transport.closePeer(peerId);
        }
        _onChange();
        return;
      }
    }
  }

  void _gone() {
    if (_room != null) {
      close();
      _onGone();
    }
  }

  void _onMessage(String guest, String text, Uint8List reply) {
    if (_room == null) {
      return;
    }

    switch (RoomNote.decode(text)) {
      case Knock(:final code):
        unawaited(_onKnock(guest, code, reply));
      case Answer(:final code):
        unawaited(_onAnswer(guest, code));
      default:
    }
  }

  Future<void> _onKnock(String guest, String code, Uint8List reply) async {
    if (_coming.containsKey(guest)) {
      return;
    }

    if (RoomCode.normalize(code) != _code) {
      _reply(reply, RoomNote.wrongCode);
      return;
    }
    // Told before an invite is made, counting the guests on their way: one
    // late for the last seat hears the room is full, not that it lost the
    // connection.
    final seats = _seats();
    if (seats.players + _coming.length >= seats.capacity) {
      _reply(reply, RoomNote.full);
      return;
    }

    final peerId = _nextPeerId();
    final coming = _Coming(peerId, Timer(guestTimeout, () => lost(peerId)));
    _coming[guest] = coming;
    _onChange();
    try {
      final sdp = await _transport.invite(peerId);
      if (_coming[guest] == coming) {
        _reply(
            reply, RoomNote.offer(OnlineCode.encode(sdp, OnlineCode.hostType)));
      }
    } catch (error) {
      debugPrint('Room invite failed: $error');
      lost(peerId);
    }
  }

  Future<void> _onAnswer(String guest, String code) async {
    final coming = _coming[guest];
    if (coming == null || coming.answered) {
      return;
    }

    coming.answered = true;
    try {
      await _transport.accept(
          coming.peerId, OnlineCode.decode(code, OnlineCode.answerType));
    } catch (error) {
      debugPrint('Room answer failed: $error');
      lost(coming.peerId);
    }
  }

  void _reply(Uint8List reply, String text) => unawaited(_lobby
      .send(reply, text)
      .catchError((Object error) => debugPrint('Room reply failed: $error')));
}

/// A guest who knocked with the right code, on its way in.
class _Coming {
  final int peerId;
  final Timer timeout;

  /// Its answer came: another is not taken.
  bool answered = false;

  _Coming(this.peerId, this.timeout);
}
