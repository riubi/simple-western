import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/online/host_transport.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/peer_transport.dart';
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

  @override
  void closePeer(int id) => closed.add(id);

  @override
  void close() {}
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

  @override
  void send(String message) {}

  @override
  void close() {}
}

void main() {
  late _FakeHost host;
  late _FakeGuest guest;
  late int joins;

  setUp(() {
    host = _FakeHost();
    guest = _FakeGuest();
    joins = 0;
  });

  Future<void> openMenu(WidgetTester tester, {bool touch = true}) =>
      tester.pumpWidget(MaterialApp(
        home: OnlineMenu(
          isTouchDevice: touch,
          onStart: (_, __) {},
          onBack: () {},
          hostTransport: () => host,
          peerTransport: () {
            joins++;
            return guest;
          },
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
    await tap(tester, 'INVITE A PLAYER');
    host.offers[id]!.complete(_sdp);
    await land(tester);
  }

  /// Opens the joining step with a host's code in the field and asks for
  /// the answer.
  Future<void> askForAnswer(WidgetTester tester) async {
    await openMenu(tester);
    await tap(tester, 'JOIN A GAME');
    await tester.enterText(
        find.byType(TextField), OnlineCode.encode(_sdp, OnlineCode.hostType));
    await tap(tester, 'GET THE ANSWER CODE');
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
    expect(find.text('GET THE ANSWER CODE'), findsNothing);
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
}
