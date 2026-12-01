import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/host_transport.dart';
import 'package:simple_western/online/invite_link.dart';
import 'package:simple_western/online/lobby.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/peer_transport.dart';
import 'package:simple_western/online/rooms.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/online_menu.dart';

/// A session description with all the code packer reads.
const _sdp = 'v=0\r\n'
    'a=candidate:2329983588 1 udp 2113937151 192.168.1.5 57242 typ host\r\n'
    'a=ice-ufrag:9CXY\r\n'
    'a=ice-pwd:JU2yeywnhDSA5+FzBsaTJvRV\r\n'
    'a=fingerprint:sha-256 3F:89:57:C9:3A:6E:F0:D4:F8:00:11:22:33:44'
    ':55:66:77:88:99:AA:BB:CC:DD:EE:FF:01:23:45:67:89:AB:CD\r\n';

class _FakeHost implements HostTransport {
  @override
  void Function(int id, String message)? onPeerMessage;
  @override
  void Function(int id)? onPeerOpen;
  @override
  void Function(int id)? onPeerClose;

  final offers = <int, Completer<String>>{};
  final accepted = <int>[];
  final closed = <int>[];

  @override
  Future<String> invite(int id) => (offers[id] = Completer()).future;

  @override
  Future<void> accept(int id, String answerSdp) async => accepted.add(id);

  @override
  void sendTo(int id, String message) {}

  bool closedAll = false;

  @override
  void closePeer(int id) => closed.add(id);

  @override
  void close() => closedAll = true;
}

class _FakeGuest implements PeerTransport {
  @override
  void Function(String message)? onMessage;
  @override
  void Function()? onOpen;
  @override
  void Function()? onClose;

  /// Made on the join, so it completes in the test's own zone.
  late final Completer<String> answer;

  @override
  Future<String> join(String offerSdp) => (answer = Completer()).future;

  bool closed = false;

  @override
  void send(String message) {}

  @override
  void close() => closed = true;
}

class _FakeHostedRoom extends HostedRoom {
  @override
  final String id;
  final updates = <RoomInfo>[];
  bool closed = false;

  _FakeHostedRoom(this.id);

  @override
  void update(RoomInfo info) => updates.add(info);

  @override
  void close() => closed = true;
}

class _FakeLobby implements Lobby {
  /// What went to a mailbox, by secret.
  final sent = <String, String>{};
  bool sendFails = false;

  /// The mailboxes watched, by secret.
  final watching = <String, void Function(String text)>{};
  final stopped = <String>[];

  /// The host's side of a room.
  _FakeHostedRoom? room;
  RoomInfo? openedWith;
  bool openFails = false;
  void Function(String guest, String text, Uint8List reply)? onMessage;
  VoidCallback? onGone;

  /// The guest's side.
  List<RoomListing> listed = [];
  bool listFails = false;
  final joined = <String>[];
  final toRoom = <(String, String)>[];
  Exception? sendToRoomError;

  static String keyOf(Uint8List secret) => secret.join(',');

  @override
  Future<void> send(Uint8List secret, String text) async {
    if (sendFails) {
      throw StateError('No lobby here');
    }
    sent[keyOf(secret)] = text;
  }

  @override
  void Function() watch(Uint8List secret, void Function(String text) onText) {
    final key = keyOf(secret);
    watching[key] = onText;
    return () {
      watching.remove(key);
      stopped.add(key);
    };
  }

  @override
  Future<HostedRoom> openRoom(
    RoomInfo info, {
    required void Function(String guest, String text, Uint8List reply)
        onMessage,
    required VoidCallback onGone,
  }) async {
    if (openFails) {
      throw StateError('No rooms here');
    }
    openedWith = info;
    this.onMessage = onMessage;
    this.onGone = onGone;
    return room = _FakeHostedRoom('3fa9c0ffee000001');
  }

  @override
  Future<List<RoomListing>> listRooms() async {
    if (listFails) {
      throw StateError('No rooms here');
    }
    return listed;
  }

  /// The n-th try gets guest key `gn` and its replies under secret n.
  @override
  Future<RoomTicket> joinRoom(RoomListing room) async {
    joined.add(room.id);
    final n = joined.length;
    return RoomTicket(
      guest: 'g$n',
      toHost: Uint8List.fromList([100 + n]),
      toGuest: Uint8List.fromList([n]),
    );
  }

  @override
  Future<void> sendToRoom(
      RoomListing room, RoomTicket ticket, String text) async {
    final error = sendToRoomError;
    if (error != null) {
      throw error;
    }
    toRoom.add((ticket.guest, text));
  }
}

RoomListing _listing(String id, {int players = 1}) => RoomListing(
      id: id,
      info: RoomInfo(survival: false, players: players, capacity: 8),
      hostKey: 'A' * 87,
    );

void main() {
  late _FakeHost host;
  late _FakeGuest guest;
  late _FakeLobby lobby;
  late int joins;
  late int backs;

  setUp(() {
    host = _FakeHost();
    guest = _FakeGuest();
    lobby = _FakeLobby();
    joins = 0;
    backs = 0;
  });

  Future<void> openMenu(WidgetTester tester, {bool touch = true}) =>
      tester.pumpWidget(MaterialApp(
        home: OnlineMenu(
          isTouchDevice: touch,
          onStart: (_, __) {},
          onBack: () => backs++,
          hostTransport: () => host,
          peerTransport: () {
            joins++;
            return guest;
          },
          lobby: () => lobby,
        ),
      ));

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
  }

  /// A finished connection step lands after the frame one pump draws.
  Future<void> land(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  /// Hosts a game and puts an invite out, its code made.
  Future<void> inviteOne(WidgetTester tester, {required int id}) async {
    await tap(tester, 'INVITE');
    host.offers[id]!.complete(_sdp);
    await land(tester);
  }

  /// Opens the joining step with a host's code in the field and asks for
  /// the answer.
  Future<void> askForAnswer(WidgetTester tester,
      {Uint8List? secret, bool touch = true}) async {
    await openMenu(tester, touch: touch);
    await tap(tester, 'JOIN A GAME');
    await land(tester);
    await tap(tester, 'JOIN BY LINK');
    await tester.enterText(find.byType(TextField),
        OnlineCode.encode(_sdp, OnlineCode.hostType, mailbox: secret));
    await tap(tester, 'JOIN');
  }

  /// The mailbox secret the invite a desktop shows carries.
  String shownSecret(WidgetTester tester) {
    final link = tester.widget<SelectableText>(find.byType(SelectableText));
    final code = InviteLink.extractCode(link.data!);
    return _FakeLobby.keyOf(
        OnlineCode.read(code, OnlineCode.hostType).mailbox!);
  }

  testWidgets('the host takes back an invite nobody answers', (tester) async {
    await openMenu(tester);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);
    expect(find.byType(QrImageView), findsOneWidget);

    await tap(tester, 'BACK');
    expect(host.closed, [1]);
    expect(find.byType(QrImageView), findsNothing);

    // The closing comes back, and reads as nothing gone wrong.
    host.onPeerClose!(1);
    await tester.pump();
    expect(find.textContaining('did not connect'), findsNothing);

    await inviteOne(tester, id: 2);
    expect(find.byType(QrImageView), findsOneWidget);
  });

  testWidgets('a desktop host shows the invite as a link to copy',
      (tester) async {
    await openMenu(tester, touch: false);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);

    expect(find.byType(QrImageView), findsNothing);
    final link = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(link.data, contains('#join='));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('CONNECT'), findsOneWidget);
    expect(find.text('SCAN'), findsNothing);
  });

  testWidgets('the host lets a guest go at once', (tester) async {
    await openMenu(tester);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);
    await tester.enterText(
        find.byType(TextField), OnlineCode.encode(_sdp, OnlineCode.answerType));
    await tap(tester, 'CONNECT');
    expect(host.accepted, [1]);

    host.onPeerOpen!(1);
    await tester.pump();
    expect(find.text('PLAYER 1'), findsOneWidget);

    // No close comes back: the slot goes all the same.
    await tap(tester, 'X');
    expect(host.closed, [1]);
    expect(find.text('PLAYER 1'), findsNothing);
  });

  testWidgets('a guest is not offered a second answer while one is made',
      (tester) async {
    await askForAnswer(tester);
    expect(find.text('Making the answer…'), findsOneWidget);
    expect(find.text('JOIN'), findsNothing);
    expect(joins, 1);
  });

  testWidgets('a code pasted after the host is gone stays', (tester) async {
    await askForAnswer(tester);
    guest.answer.complete(_sdp);
    await land(tester);

    // The channel's end, then the connection's.
    guest.onClose!();
    await tester.pump();
    final invite = OnlineCode.encode(_sdp, OnlineCode.hostType);
    await tester.enterText(find.byType(TextField), invite);
    guest.onClose!();
    await tester.pump();

    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        invite);
  });

  testWidgets('a guest shows its answer until the host lets it in',
      (tester) async {
    await askForAnswer(tester);
    guest.answer.complete(_sdp);
    await land(tester);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('Waiting for the host to start…'), findsNothing);

    guest.onMessage!(OnlineMessage.encodeHello(1));
    guest.onMessage!(OnlineMessage.encodeRoster(const MatchSetup(
      seed: 0,
      roster: [
        RosterEntry(
            id: 0,
            fighter: Fighter.drifter,
            team: 0,
            driver: MatchSetup.hostDriver),
        RosterEntry(id: 1, fighter: Fighter.outlaw, team: 1, driver: '1'),
      ],
    )));
    await tester.pump();
    expect(find.byType(QrImageView), findsNothing);
    expect(find.text('Waiting for the host to start…'), findsOneWidget);
    expect(find.text('YOU'), findsOneWidget);
  });

  testWidgets('the host takes an answer the mailbox brings', (tester) async {
    await openMenu(tester);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);
    expect(lobby.watching, hasLength(1));

    lobby.watching.values
        .single(OnlineCode.encode(_sdp, OnlineCode.answerType));
    await land(tester);
    expect(host.accepted, [1]);

    host.onPeerOpen!(1);
    await tester.pump();
    expect(find.text('PLAYER 1'), findsOneWidget);
    expect(lobby.watching, isEmpty);
    expect(lobby.stopped, hasLength(1));
  });

  testWidgets('a mailed answer waits while a pasted one connects',
      (tester) async {
    await openMenu(tester);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);
    final answer = OnlineCode.encode(_sdp, OnlineCode.answerType);
    await tester.enterText(find.byType(TextField), answer);
    await tap(tester, 'CONNECT');

    lobby.watching.values.single(answer);
    await land(tester);
    expect(host.accepted, [1]);
  });

  testWidgets('a mailed code of the wrong side reads as a pasted one',
      (tester) async {
    await openMenu(tester);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);

    lobby.watching.values.single(OnlineCode.encode(_sdp, OnlineCode.hostType));
    await land(tester);
    expect(host.accepted, isEmpty);
    expect(find.textContaining('code of the other side'), findsOneWidget);
    // Still waiting: a right one may follow.
    expect(lobby.watching, hasLength(1));
  });

  testWidgets('taking back an invite stops waiting for its answer',
      (tester) async {
    await openMenu(tester);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);

    await tap(tester, 'BACK');
    expect(lobby.watching, isEmpty);
    expect(lobby.stopped, hasLength(1));
  });

  testWidgets('an invite that did not connect stops waiting', (tester) async {
    await openMenu(tester);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);
    lobby.watching.values
        .single(OnlineCode.encode(_sdp, OnlineCode.answerType));
    await land(tester);

    host.onPeerClose!(1);
    await tester.pump();
    expect(find.textContaining('did not connect'), findsOneWidget);
    expect(lobby.watching, isEmpty);
  });

  testWidgets('leaving the lobby stops waiting for an answer', (tester) async {
    await openMenu(tester);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);

    await tester.pumpWidget(const SizedBox());
    expect(lobby.watching, isEmpty);
  });

  testWidgets('each invite waits in a mailbox of its own', (tester) async {
    await openMenu(tester, touch: false);
    await tap(tester, 'HOST A GAME');
    await inviteOne(tester, id: 1);
    final first = shownSecret(tester);
    expect(lobby.watching.keys, [first]);

    await tap(tester, 'BACK');
    await inviteOne(tester, id: 2);
    final second = shownSecret(tester);
    expect(second, isNot(first));
    expect(lobby.watching.keys, [second]);
  });

  testWidgets('a guest mails its answer to the mailbox of the invite',
      (tester) async {
    final secret = Lobby.newSecret();
    await askForAnswer(tester, secret: secret, touch: false);
    guest.answer.complete(_sdp);
    await land(tester);

    final answer = OnlineCode.encode(_sdp, OnlineCode.answerType);
    expect(lobby.sent, {_FakeLobby.keyOf(secret): answer});
    expect(find.textContaining('Sent to the host'), findsOneWidget);
    // Still there, for a host that doesn't get it.
    expect(tester.widget<SelectableText>(find.byType(SelectableText)).data,
        answer);
  });

  testWidgets('a guest asks to send the answer back when mailing fails',
      (tester) async {
    lobby.sendFails = true;
    await askForAnswer(tester, secret: Lobby.newSecret(), touch: false);
    guest.answer.complete(_sdp);
    await land(tester);

    expect(find.textContaining('Sent to the host'), findsNothing);
    expect(find.text('Send this answer\nback to the host.'), findsOneWidget);
  });

  testWidgets('an invite without a mailbox leaves the answer to send by hand',
      (tester) async {
    await askForAnswer(tester, touch: false);
    guest.answer.complete(_sdp);
    await land(tester);

    expect(lobby.sent, isEmpty);
    expect(find.text('Send this answer\nback to the host.'), findsOneWidget);
  });

  group('BACK', () {
    testWidgets('leaves the host lobby for the pick, letting the game go',
        (tester) async {
      await openMenu(tester, touch: false);
      await tap(tester, 'HOST A GAME');
      await tap(tester, 'OPEN ROOM');
      await land(tester);
      await inviteOne(tester, id: 1);

      // The invite first, then the lobby.
      await tap(tester, 'BACK');
      expect(find.text('INVITE'), findsOneWidget);
      await tap(tester, 'BACK');
      expect(find.text('HOST A GAME'), findsOneWidget);
      expect(backs, 0);
      expect(host.closedAll, isTrue);
      expect(lobby.room!.closed, isTrue);
      expect(lobby.watching, isEmpty);

      await tap(tester, 'BACK');
      expect(backs, 1);
    });

    testWidgets('a host that came back hosts afresh', (tester) async {
      await openMenu(tester);
      await tap(tester, 'HOST A GAME');
      await tap(tester, 'ADD BOT');
      expect(find.text('BOT'), findsOneWidget);
      await tap(tester, 'BACK');

      await tap(tester, 'HOST A GAME');
      expect(find.text('BOT'), findsNothing);
      expect(find.text('YOU'), findsOneWidget);
    });

    testWidgets('steps back from the link to the list, then the pick',
        (tester) async {
      await openMenu(tester, touch: false);
      await tap(tester, 'JOIN A GAME');
      await land(tester);
      await tap(tester, 'JOIN BY LINK');
      expect(find.byType(TextField), findsOneWidget);

      await tap(tester, 'BACK');
      expect(find.text('JOIN BY LINK'), findsOneWidget);
      await tap(tester, 'BACK');
      expect(find.text('HOST A GAME'), findsOneWidget);
      expect(backs, 0);
    });

    testWidgets('takes a guest from its answer back to the link',
        (tester) async {
      await askForAnswer(tester, touch: false);
      guest.answer.complete(_sdp);
      await land(tester);

      await tap(tester, 'BACK');
      expect(guest.closed, isTrue);
      expect(find.text('JOIN'), findsOneWidget);
      // The host's link is there to try again.
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isNotEmpty);
      // Its connection's end is no news.
      guest.onClose!();
      await tester.pump();
      expect(
          find.textContaining('connection to the host closed'), findsNothing);
    });

    testWidgets('takes a guest let in out of the game', (tester) async {
      await askForAnswer(tester);
      guest.answer.complete(_sdp);
      await land(tester);
      guest.onMessage!(OnlineMessage.encodeRoster(const MatchSetup(
        seed: 0,
        roster: [
          RosterEntry(
              id: 0,
              fighter: Fighter.drifter,
              team: 0,
              driver: MatchSetup.hostDriver),
        ],
      )));
      await tester.pump();
      expect(find.text('Waiting for the host to start…'), findsOneWidget);

      await tap(tester, 'BACK');
      expect(guest.closed, isTrue);
      expect(find.text('HOST A GAME'), findsOneWidget);
      expect(backs, 0);
    });
  });

  group('rooms', () {
    /// Hosts a game and puts it on the list.
    Future<void> openRoom(WidgetTester tester) async {
      await openMenu(tester, touch: false);
      await tap(tester, 'HOST A GAME');
      await tap(tester, 'OPEN ROOM');
      await land(tester);
    }

    /// The room code the host's screen shows.
    String shownRoomCode(WidgetTester tester) {
      final shown = tester.widget<GameText>(find.byWidgetPredicate((widget) =>
          widget is GameText &&
          RegExp(r'^[A-Z0-9]{3}-[A-Z0-9]{3}$').hasMatch(widget.text)));
      return shown.text;
    }

    String replyTo(int secret) =>
        _FakeLobby.keyOf(Uint8List.fromList([secret]));

    /// A guest knocks on the open room with [code], the reply going under
    /// secret [reply].
    void knock(String guest, String code, int reply) => lobby.onMessage!(
        guest, RoomNote.knock(code), Uint8List.fromList([reply]));

    testWidgets('a host lists its room with the seats and shows the code',
        (tester) async {
      await openRoom(tester);
      expect(lobby.openedWith,
          const RoomInfo(survival: false, players: 1, capacity: 8));
      expect(find.text('Room 3FA9C0FF is listed. Its code:'), findsOneWidget);
      expect(shownRoomCode(tester), isNotEmpty);
      expect(find.text('OPEN ROOM'), findsNothing);
      expect(find.text('CLOSE ROOM'), findsOneWidget);
    });

    testWidgets('a knock with the right code comes in', (tester) async {
      await openRoom(tester);
      // Typed the way a guest might.
      knock('g1', shownRoomCode(tester).toLowerCase(), 9);
      await land(tester);
      expect(find.text('A player is coming in…'), findsOneWidget);

      host.offers[1]!.complete(_sdp);
      await land(tester);
      final offer = RoomNote.decode(lobby.sent[replyTo(9)]!);
      expect(offer, isA<Offer>());
      expect(OnlineCode.decode((offer! as Offer).code, OnlineCode.hostType),
          contains('a=ice-ufrag:'));

      lobby.onMessage!(
          'g1',
          RoomNote.answer(OnlineCode.encode(_sdp, OnlineCode.answerType)),
          Uint8List.fromList([9]));
      await land(tester);
      expect(host.accepted, [1]);

      host.onPeerOpen!(1);
      await tester.pump();
      expect(find.text('PLAYER 1'), findsOneWidget);
      expect(find.text('A player is coming in…'), findsNothing);
      expect(lobby.room!.updates.last,
          const RoomInfo(survival: false, players: 2, capacity: 8));
    });

    testWidgets('a room guest is let in on its first answer only',
        (tester) async {
      await openRoom(tester);
      knock('g1', shownRoomCode(tester), 9);
      await land(tester);
      host.offers[1]!.complete(_sdp);
      await land(tester);

      final answer =
          RoomNote.answer(OnlineCode.encode(_sdp, OnlineCode.answerType));
      lobby.onMessage!('g1', answer, Uint8List.fromList([9]));
      lobby.onMessage!('g1', answer, Uint8List.fromList([9]));
      // Nor does another guest's answer stand in for it, nor a second knock.
      lobby.onMessage!('g2', answer, Uint8List.fromList([10]));
      knock('g1', shownRoomCode(tester), 9);
      await land(tester);
      expect(host.accepted, [1]);
      expect(host.offers.keys, [1]);
    });

    testWidgets('a room that cannot open leaves the link', (tester) async {
      lobby.openFails = true;
      await openRoom(tester);
      expect(find.textContaining('Could not open a room.'), findsOneWidget);
      expect(find.text('OPEN ROOM'), findsOneWidget);
    });

    testWidgets('a knock with a wrong code is turned away', (tester) async {
      await openRoom(tester);
      knock('g1', 'ZZZZZZ', 9);
      await land(tester);
      expect(lobby.sent, {replyTo(9): RoomNote.wrongCode});
      expect(host.offers, isEmpty);
    });

    testWidgets('a full room says so before inviting', (tester) async {
      await openRoom(tester);
      for (var i = 0; i < 7; i++) {
        await tap(tester, 'ADD BOT');
      }
      knock('g1', shownRoomCode(tester), 9);
      await land(tester);
      expect(lobby.sent, {replyTo(9): RoomNote.full});
      expect(host.offers, isEmpty);
      expect(lobby.room!.updates.last,
          const RoomInfo(survival: false, players: 8, capacity: 8));
    });

    testWidgets('the guests on their way take seats too', (tester) async {
      await openRoom(tester);
      for (var i = 0; i < 6; i++) {
        await tap(tester, 'ADD BOT');
      }
      final code = shownRoomCode(tester);
      knock('g1', code, 9);
      knock('g2', code, 10);
      await land(tester);
      expect(host.offers.keys, [1]);
      expect(lobby.sent, {replyTo(10): RoomNote.full});
    });

    testWidgets('a room guest who never comes in goes after a while',
        (tester) async {
      await openRoom(tester);
      knock('g1', shownRoomCode(tester), 9);
      await land(tester);
      host.offers[1]!.complete(_sdp);
      await land(tester);

      await tester.pump(const Duration(seconds: 61));
      expect(host.closed, [1]);
      expect(find.text('A player is coming in…'), findsNothing);
      // The room stays.
      expect(lobby.room!.closed, isFalse);
    });

    testWidgets('a room guest whose connection fails goes quietly',
        (tester) async {
      await openRoom(tester);
      knock('g1', shownRoomCode(tester), 9);
      await land(tester);
      host.offers[1]!.complete(_sdp);
      await land(tester);

      host.onPeerClose!(1);
      await tester.pump();
      expect(find.textContaining('did not connect'), findsNothing);
      expect(find.text('A player is coming in…'), findsNothing);
    });

    testWidgets('only an update with new seats goes to the list',
        (tester) async {
      await openRoom(tester);
      await tap(tester, 'ADD BOT');
      expect(lobby.room!.updates, hasLength(1));
      // A bot's weapon changes nothing on the list.
      await tester.tap(find.text('<').last);
      await tester.pump();
      expect(lobby.room!.updates, hasLength(1));
    });

    testWidgets('starting the match closes the room', (tester) async {
      await openRoom(tester);
      await tap(tester, 'ADD BOT');
      await tap(tester, 'START');
      expect(lobby.room!.closed, isTrue);
    });

    testWidgets('leaving the lobby closes the room', (tester) async {
      await openRoom(tester);
      await tester.pumpWidget(const SizedBox());
      expect(lobby.room!.closed, isTrue);
    });

    testWidgets('a room the site dropped can be opened again', (tester) async {
      await openRoom(tester);
      lobby.onGone!();
      await tester.pump();
      expect(find.textContaining('The room closed.'), findsOneWidget);
      expect(find.text('OPEN ROOM'), findsOneWidget);
    });

    /// Opens the list, picks the room and knocks with [code].
    Future<void> knockOn(WidgetTester tester, String label,
        {String code = 'k7q-m2x'}) async {
      await tap(tester, label);
      await tester.enterText(find.byType(TextField), code);
      await tap(tester, 'ENTER');
      await land(tester);
    }

    Future<void> findRooms(WidgetTester tester) async {
      await openMenu(tester, touch: false);
      await tap(tester, 'JOIN A GAME');
      await land(tester);
    }

    testWidgets('a guest finds a room and comes in with its code',
        (tester) async {
      lobby.listed = [_listing('3fa9c0ffee000001')];
      await findRooms(tester);
      await knockOn(tester, '3FA9C0FF DUEL 1/8');
      expect(lobby.joined, ['3fa9c0ffee000001']);
      expect(lobby.toRoom, [('g1', RoomNote.knock('K7QM2X'))]);
      expect(find.text('Knocking on room 3FA9C0FF…'), findsOneWidget);

      lobby.watching[replyTo(1)]!(
          RoomNote.offer(OnlineCode.encode(_sdp, OnlineCode.hostType)));
      await land(tester);
      expect(find.text('Connecting to room 3FA9C0FF…'), findsOneWidget);
      expect(lobby.watching, isEmpty);

      guest.answer.complete(_sdp);
      await land(tester);
      expect(lobby.toRoom.last, (
        'g1',
        RoomNote.answer(OnlineCode.encode(_sdp, OnlineCode.answerType))
      ));

      guest.onMessage!(OnlineMessage.encodeHello(1));
      guest.onMessage!(OnlineMessage.encodeRoster(const MatchSetup(
        seed: 0,
        roster: [
          RosterEntry(
              id: 0,
              fighter: Fighter.drifter,
              team: 0,
              driver: MatchSetup.hostDriver),
          RosterEntry(id: 1, fighter: Fighter.outlaw, team: 1, driver: '1'),
        ],
      )));
      await tester.pump();
      expect(find.text('Waiting for the host to start…'), findsOneWidget);
      expect(find.text('YOU'), findsOneWidget);

      // Let in, no timeout follows.
      await tester.pump(const Duration(seconds: 91));
      expect(find.textContaining('did not answer'), findsNothing);
    });

    testWidgets('a wrong code takes the guest back to the code',
        (tester) async {
      lobby.listed = [_listing('3fa9c0ffee000001')];
      await findRooms(tester);
      await knockOn(tester, '3FA9C0FF DUEL 1/8');
      lobby.watching[replyTo(1)]!(RoomNote.wrongCode);
      await land(tester);

      expect(find.text('Wrong code. Check it with the host.'), findsOneWidget);
      expect(find.text('ENTER'), findsOneWidget);
      expect(lobby.watching, isEmpty);
    });

    testWidgets('a full room takes the guest back to the list', (tester) async {
      lobby.listed = [_listing('3fa9c0ffee000001')];
      await findRooms(tester);
      await knockOn(tester, '3FA9C0FF DUEL 1/8');
      lobby.watching[replyTo(1)]!(RoomNote.full);
      await land(tester);

      expect(find.text('That room is full.'), findsOneWidget);
      expect(find.text('3FA9C0FF DUEL 1/8'), findsOneWidget);
    });

    testWidgets('a room that closed takes the guest back to the list',
        (tester) async {
      lobby.listed = [_listing('3fa9c0ffee000001')];
      lobby.sendToRoomError = const RoomGone();
      await findRooms(tester);
      await knockOn(tester, '3FA9C0FF DUEL 1/8');

      expect(find.text('That room has closed.'), findsOneWidget);
      expect(find.text('ENTER'), findsNothing);
    });

    testWidgets('a busy room takes the guest back to the list', (tester) async {
      lobby.listed = [_listing('3fa9c0ffee000001')];
      lobby.sendToRoomError = const RoomBusy();
      await findRooms(tester);
      await knockOn(tester, '3FA9C0FF DUEL 1/8');

      expect(find.text('That room takes no more knocks\nfor a while.'),
          findsOneWidget);
      expect(lobby.watching, isEmpty);
    });

    testWidgets('a guest gives up on a host that does not answer',
        (tester) async {
      lobby.listed = [_listing('3fa9c0ffee000001')];
      await findRooms(tester);
      await knockOn(tester, '3FA9C0FF DUEL 1/8');

      await tester.pump(const Duration(seconds: 91));
      expect(find.textContaining('The host did not answer.'), findsOneWidget);
      expect(find.text('ENTER'), findsOneWidget);
      expect(lobby.watching, isEmpty);
    });

    testWidgets('a short code is not knocked with', (tester) async {
      lobby.listed = [_listing('3fa9c0ffee000001')];
      await findRooms(tester);
      await knockOn(tester, '3FA9C0FF DUEL 1/8', code: 'K7Q');

      expect(lobby.joined, isEmpty);
      expect(lobby.toRoom, isEmpty);
      expect(
          find.text('A room code has six letters and digits.'), findsOneWidget);
    });

    testWidgets('a guest is told where rooms are not to be had',
        (tester) async {
      lobby.listFails = true;
      await findRooms(tester);
      expect(find.textContaining('No room list here'), findsOneWidget);
      expect(find.text('JOIN BY LINK'), findsOneWidget);
    });

    testWidgets('the list keeps the rooms in their places', (tester) async {
      lobby.listed = [
        _listing('aaaa000000000001'),
        _listing('bbbb000000000002')
      ];
      await findRooms(tester);

      // The site lists the newest first, and one of them has gone.
      lobby.listed = [
        _listing('cccc000000000003'),
        _listing('bbbb000000000002', players: 2),
      ];
      await tester.pump(const Duration(seconds: 4));
      await land(tester);

      expect(find.text('AAAA0000 DUEL 1/8'), findsNothing);
      final b = tester.getTopLeft(find.text('BBBB0000 DUEL 2/8')).dy;
      final c = tester.getTopLeft(find.text('CCCC0000 DUEL 1/8')).dy;
      expect(b, lessThan(c));
    });
  });
}
