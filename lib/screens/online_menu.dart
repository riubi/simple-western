import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/interface/game_text_style.dart';
import 'package:simple_western/online/host_transport.dart';
import 'package:simple_western/online/invite_link.dart';
import 'package:simple_western/online/lobby.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/online_session.dart';
import 'package:simple_western/online/peer_transport.dart';
import 'package:simple_western/online/qr_scan.dart';
import 'package:simple_western/online/room_door.dart';
import 'package:simple_western/online/rooms.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/mode_switch.dart';
import 'package:simple_western/screens/widgets/qr_scanner.dart';
import 'package:simple_western/screens/widgets/roster_panel.dart';

/// A host goes from the [pick] to [hosting]. A guest goes to the [rooms] on
/// the list, and from there either to a room's [roomCode], [knocking] with
/// it, or by the host's link to [joining], pasting or scanning it, and
/// [answering], showing its answer back; either way to [joined] once the
/// host lets it in. BACK goes a step back.
enum _Step {
  pick,
  hosting,
  joining,
  answering,
  rooms,
  roomCode,
  knocking,
  joined
}

/// The online game lobby. The host's invite goes to the guest by hand: a
/// link on desktops, a QR the other phone's camera scans. The guest's answer
/// comes back through the site's mailbox, or the same way by hand where it
/// doesn't. The browsers connect to each other directly. The host is the
/// centre of the star: every guest swaps codes with it alone, and it relays
/// the gameplay messages between the guests.
///
/// A host can also list its game as a room: guests pick it from the list
/// and come in with the room code the host gives them, no link needed.
class OnlineMenu extends StatefulWidget {
  /// Phones and tablets get the QR flow; desktops get links and codes.
  final bool isTouchDevice;
  final void Function(OnlineSession session, MatchSetup setup) onStart;
  final VoidCallback onBack;

  /// Where the connections and the answers' way back come from: the
  /// browser's, or a test's.
  final HostTransport Function() hostTransport;
  final PeerTransport Function() peerTransport;
  final Lobby Function() lobby;

  const OnlineMenu({
    required this.isTouchDevice,
    required this.onStart,
    required this.onBack,
    this.hostTransport = HostTransport.new,
    this.peerTransport = PeerTransport.new,
    this.lobby = Lobby.new,
    super.key,
  });

  @override
  State<OnlineMenu> createState() => _OnlineMenuState();
}

class _OnlineMenuState extends State<OnlineMenu> {
  /// A page keeps the version it was loaded with, and an installed game
  /// the one it cached, until it is reloaded.
  static const _otherVersion =
      'That code is from another version of the game.\n'
      'Reload the page on both screens.';
  static const _notACode =
      "That's a code of the other side,\nor no code at all.";

  static const _statusSize = 14.0;

  /// The field a guest pastes the host's link in.
  static const _fieldWidth = 480.0;

  /// The handover's column beside the code.
  static const _sideWidth = 360.0;
  static const _sideGap = 24.0;

  /// A guest waits this long from its knock to the host letting it in: the
  /// host's page may have to wake from the background to take the knock.
  static const _knockTimeout = Duration(seconds: 90);

  static const _listEvery = Duration(seconds: 4);

  /// As many rooms as the board holds buttons for.
  static const _shownRooms = 6;

  OnlineSession? _session;

  /// Host only: the invites go through it, the session routes the rest.
  HostTransport? _hostTransport;
  int _nextPeerId = 1;

  /// Which guest holds which roster entry, so a leaving guest's slot goes.
  final Map<int, int> _peerEntries = {};

  /// One invite at a time.
  int? _invitingId;

  late final Lobby _lobby = widget.lobby();

  /// Host only: stops waiting for the invite's answer in its mailbox.
  void Function()? _stopWatching;

  /// Guest only: the answer went back through the mailbox.
  bool _answerMailed = false;

  /// Host only: its room on the list, and the guests coming in through it.
  RoomDoor? _door;

  /// Guest only: the rooms on the list, in the order they came.
  List<RoomListing> _listings = const [];

  /// Whether the site lists rooms at all; unknown until it answers.
  bool? _roomsListed;
  Timer? _listTimer;
  RoomListing? _chosenRoom;

  /// Guest only: stops waiting for the host's reply to a knock.
  void Function()? _stopWaitingForReply;
  Timer? _knockTimer;
  String _knockStatus = '';

  MatchSetup _setup = const MatchSetup(seed: 0, roster: []);
  _Step _step = _Step.pick;

  String? _ownCode;
  String? _error;
  bool _busy = false;
  bool _scanAvailable = false;
  bool _scanning = false;

  /// The lobby goes away when the match starts, but the channels stay.
  bool _started = false;

  final _codeInput = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scanAvailable = widget.isTouchDevice && qrScanAvailable();
    // The page itself came in by an invite link: skip straight to answering.
    final pending = InviteLink.takePendingCode();
    if (pending != null) {
      _step = _Step.joining;
      _codeInput.text = pending;
      _join();
    }
  }

  @override
  void dispose() {
    // The match keeps the channels.
    _shutDown(keepSession: _started);
    _codeInput.dispose();
    super.dispose();
  }

  /// Stops all the lobby has running: the list, the waits on the site, the
  /// room and, unless kept, the connection.
  void _shutDown({bool keepSession = false}) {
    _listTimer?.cancel();
    _stopWatchingMailbox();
    _endKnock();
    _door?.close();
    _door = null;
    if (!keepSession) {
      _closeSession();
    }
  }

  /// Closes the connection quietly: its end is no news to this screen.
  void _closeSession() {
    final session = _session;
    _session = null;
    session?.onClosed = null;
    session?.close();
  }

  /// Back to the pick, with nothing of the game put together left.
  void _toPick() {
    _shutDown();
    setState(() {
      _hostTransport = null;
      _peerEntries.clear();
      _invitingId = null;
      _ownCode = null;
      _listings = const [];
      _roomsListed = null;
      _chosenRoom = null;
      _busy = false;
      _scanning = false;
      _answerMailed = false;
      _error = null;
      _codeInput.clear();
      _setup = const MatchSetup(seed: 0, roster: []);
      _step = _Step.pick;
    });
  }

  void _back() {
    switch (_step) {
      case _Step.pick:
        widget.onBack();
      case _Step.hosting when _awaitingAnswer:
        // An invite nobody answers is taken back, not the whole game.
        _dropInvite();
      case _Step.hosting || _Step.rooms || _Step.joined:
        _toPick();
      case _Step.roomCode:
        _findRooms();
      case _Step.knocking:
        _cancelKnock();
      case _Step.joining:
        _closeSession();
        _codeInput.clear();
        _findRooms();
      case _Step.answering:
        // The host's link stays in the field, to try again.
        _closeSession();
        setState(() {
          _step = _Step.joining;
          _ownCode = null;
          _answerMailed = false;
          _busy = false;
          _error = null;
        });
    }
  }

  void _host() {
    final transport = widget.hostTransport();
    final session = OnlineSession.host(transport);
    session.onPeerOpen = _onPeerOpen;
    session.onPeerClose = _onPeerClose;
    late final RoomDoor door;
    door = RoomDoor(
      lobby: _lobby,
      transport: transport,
      nextPeerId: () => _nextPeerId++,
      seats: () => RoomInfo.of(_setup),
      onChange: () {
        if (mounted) setState(() {});
      },
      onGone: () {
        if (mounted && _door == door) {
          setState(() =>
              _error = 'The room closed.\nOpen it again for more players.');
        }
      },
    );
    _door = door;
    setState(() {
      _session = session;
      _hostTransport = transport;
      _setup = const MatchSetup(seed: 0, roster: [
        RosterEntry(
            id: 0,
            fighter: Fighter.drifter,
            team: 0,
            driver: MatchSetup.hostDriver),
      ]);
      _step = _Step.hosting;
      _error = null;
    });
  }

  Future<void> _invite() async {
    final id = _nextPeerId++;
    final mailbox = Lobby.newSecret();
    setState(() {
      _invitingId = id;
      _busy = true;
      _error = null;
      // The field keeps the last guest's answer: a stale one breaks the
      // new invite with a confusing error.
      _codeInput.clear();
    });
    try {
      final sdp = await _hostTransport!.invite(id);
      // Taken back while it was being made.
      if (!mounted || _invitingId != id) return;
      setState(() {
        _ownCode =
            OnlineCode.encode(sdp, OnlineCode.hostType, mailbox: mailbox);
        _busy = false;
      });
      _stopWatching =
          _lobby.watch(mailbox, (answer) => _onMailedAnswer(id, answer));
    } catch (error) {
      debugPrint('Invite failed: $error');
      if (mounted && _invitingId == id) {
        _dropInvite(error: 'Could not create an invite. Another browser?');
      }
    }
  }

  /// The answer comes in as if pasted, unless one pasted or scanned is
  /// connecting already.
  void _onMailedAnswer(int id, String answer) {
    if (!mounted || _invitingId != id || _busy) {
      return;
    }

    _codeInput.text = answer;
    _acceptAnswer();
  }

  void _stopWatchingMailbox() {
    _stopWatching?.call();
    _stopWatching = null;
  }

  Future<void> _openRoom() async {
    final door = _door!;
    setState(() => _error = null);
    try {
      await door.open();
    } catch (error) {
      debugPrint('Opening a room failed: $error');
      // Not for a lobby left since.
      if (mounted && _door == door) {
        setState(() =>
            _error = 'Could not open a room.\nInvite with a link instead.');
      }
    }
  }

  /// Takes the invite out back, its connection with it, and returns to the
  /// lobby: the guest may never answer. It is forgotten before the
  /// connection closes, so the closing doesn't read as a failed answer.
  void _dropInvite({String? error}) {
    final id = _invitingId;
    if (id == null) {
      return;
    }

    _stopWatchingMailbox();
    setState(() {
      _invitingId = null;
      _ownCode = null;
      _busy = false;
      _scanning = false;
      _error = error;
      _codeInput.clear();
    });
    _hostTransport!.closePeer(id);
  }

  Future<void> _acceptAnswer() async {
    final id = _invitingId;
    // A double press, or a scan on top of a press, takes it once.
    if (id == null || _busy) {
      return;
    }

    setState(() {
      _busy = true;
      _scanning = false;
    });
    void fail(String error) {
      if (_invitingId == id) {
        _fail(error);
      }
    }

    try {
      await _hostTransport!.accept(
          id,
          OnlineCode.decode(
              InviteLink.extractCode(_codeInput.text), OnlineCode.answerType));
      // Stays busy: onPeerOpen fills the slot when the channel opens.
      if (!mounted || _invitingId != id) return;
      setState(() => _error = null);
    } on OtherVersionCode {
      fail(_otherVersion);
    } on FormatException {
      fail(_notACode);
    } catch (error) {
      debugPrint('Accept failed: $error');
      fail('Could not take the answer. A fresh invite?');
    }
  }

  void _onPeerOpen(int id) {
    final byRoom = _door?.isComing(id) ?? false;
    // Only the invite out, or a room's guest on its way, lets a guest in:
    // one that opens after it was let go, or after the match started
    // without it, has no place.
    if (!mounted || _started || (_invitingId != id && !byRoom)) {
      _hostTransport?.closePeer(id);
      return;
    }

    if (_setup.isFull) {
      if (byRoom) {
        _door!.lost(id);
      } else {
        _dropInvite(error: 'The game is full.');
      }
      return;
    }

    if (byRoom) {
      _door!.arrived(id);
    } else {
      _stopWatchingMailbox();
    }
    setState(() {
      if (!byRoom) {
        _invitingId = null;
        _ownCode = null;
        _busy = false;
        _scanning = false;
      }
      // A survival gathers everyone in one team.
      _setup = _setup.added('$id', team: _setup.survival ? 0 : null);
      _peerEntries[id] = _setup.roster.last.id;
      _broadcastRoster();
    });
  }

  void _onPeerClose(int id) {
    // A guest leaving mid-match leaves its figure standing; only the lobby
    // takes the slot back.
    if (!mounted || _started) {
      return;
    }

    if (_door?.isComing(id) ?? false) {
      _door!.lost(id);
      return;
    }

    // A guest never came in on this invite: the answer didn't connect.
    final connecting = _invitingId == id;
    final entryId = _peerEntries.remove(id);
    // Already gone: an invite taken back, or a guest let go.
    if (!connecting && entryId == null) {
      return;
    }

    if (connecting) {
      _stopWatchingMailbox();
    }
    setState(() {
      if (entryId != null) {
        _setup = _setup.removed(entryId);
      }
      if (connecting) {
        _invitingId = null;
        _ownCode = null;
        _busy = false;
        _scanning = false;
        _codeInput.clear();
        _error = 'That answer did not connect. A fresh invite?';
      }
      _broadcastRoster();
    });
  }

  void _edit(MatchSetup Function(MatchSetup) change) => setState(() {
        _setup = change(_setup);
        _broadcastRoster();
      });

  void _remove(int id) {
    final entry = _setup.roster.firstWhere((entry) => entry.id == id);
    if (entry.driver != MatchSetup.botDriver) {
      // The slot goes at once rather than on the channel's close: not every
      // browser reports a close it made itself.
      final peerId = int.parse(entry.driver);
      _peerEntries.remove(peerId);
      _hostTransport!.closePeer(peerId);
    }
    _edit((setup) => setup.removed(id));
  }

  void _moveTeam(int id) => _edit((setup) => setup.movedToOtherTeam(id));

  void _broadcastRoster() {
    _session!.send(OnlineMessage.encodeRoster(_setup));
    _door?.seatsChanged();
  }

  void _start() {
    final setup = _setup.withSeed(Random().nextInt(1 << 31));
    _session!.send(OnlineMessage.encodeStart(setup));
    // Nobody comes in mid-match.
    _door?.close();
    _started = true;
    widget.onStart(_session!, setup);
  }

  Future<void> _join() async {
    // One answer at a time: a second one would close the first one's
    // connection halfway.
    if (_busy) {
      return;
    }

    final transport = widget.peerTransport();
    // The channel gone before the match started lets a fresh code in.
    final session = _guestSession(
        transport,
        () => setState(() {
              _step = _Step.joining;
              _ownCode = null;
              _busy = false;
              _codeInput.clear();
              _error =
                  'The connection to the host closed.\nAsk for a fresh invite.';
            }));

    setState(() {
      _session = session;
      _busy = true;
      _error = null;
      _answerMailed = false;
      // The code is in the field now: the answer takes the camera's place.
      _scanning = false;
    });
    void fail(String error) {
      if (_session == session) {
        _fail(error);
      }
    }

    try {
      final invite = OnlineCode.read(
          InviteLink.extractCode(_codeInput.text), OnlineCode.hostType);
      final sdp = await transport.join(invite.sdp);
      if (!mounted || _session != session) return;
      final answer = OnlineCode.encode(sdp, OnlineCode.answerType);
      setState(() {
        _ownCode = answer;
        _step = _Step.answering;
        _busy = false;
      });
      final mailbox = invite.mailbox;
      if (mailbox != null) {
        unawaited(_mailAnswer(session, mailbox, answer));
      }
    } on OtherVersionCode {
      fail(_otherVersion);
    } on FormatException {
      fail(_notACode);
    } catch (error) {
      debugPrint('Join failed: $error');
      fail('Could not reach the host. Another browser?');
    }
  }

  /// A guest's session, by an invite or a room alike: the first roster says
  /// the host let it in. [onLost] takes a channel gone before the match.
  OnlineSession _guestSession(PeerTransport transport, VoidCallback onLost) {
    final session = OnlineSession.guest(transport);
    session.onMessage = (message) {
      if (!mounted || _session != session) {
        return;
      }

      switch (message) {
        case RosterMessage(:final setup):
          // The answer, or the knock, has done its job.
          _endKnock();
          setState(() {
            _setup = setup;
            _step = _Step.joined;
            _ownCode = null;
          });
        case StartMessage(:final setup):
          _started = true;
          widget.onStart(session, setup);
        default:
      }
    };
    session.onClosed = () {
      // Some browsers report the end twice, the channel's and the
      // connection's: the second would wipe a code typed since.
      session.onClosed = null;
      if (!mounted || _started || _session != session) {
        return;
      }

      onLost();
    };
    return session;
  }

  void _findRooms({String? error}) {
    _endKnock();
    setState(() {
      _step = _Step.rooms;
      _chosenRoom = null;
      _busy = false;
      _scanning = false;
      _error = error;
    });
    _listTimer?.cancel();
    _listTimer = Timer.periodic(_listEvery, (_) => _refreshRooms());
    _refreshRooms();
  }

  void _joinByLink() {
    _listTimer?.cancel();
    setState(() {
      _step = _Step.joining;
      _error = null;
      _codeInput.clear();
    });
  }

  Future<void> _refreshRooms() async {
    try {
      final fresh = await _lobby.listRooms();
      if (!mounted || _step != _Step.rooms) return;
      setState(() {
        _roomsListed = true;
        _listings = _inPlace(_listings, fresh);
      });
    } catch (error) {
      debugPrint('Listing the rooms failed: $error');
      // A list that came once stays through a missed refresh.
      if (mounted && _step == _Step.rooms && _roomsListed == null) {
        setState(() => _roomsListed = false);
      }
    }
  }

  /// The rooms on screen keep their places, so a refresh doesn't slide the
  /// pick onto another room; new ones go at the end.
  static List<RoomListing> _inPlace(
      List<RoomListing> shown, List<RoomListing> fresh) {
    final byId = {for (final room in fresh) room.id: room};
    return [
      for (final room in shown)
        if (byId.remove(room.id) case final kept?) kept,
      ...byId.values,
    ];
  }

  static String _modeName(RoomInfo info) => info.survival ? 'SURVIVAL' : 'DUEL';

  static String _seats(RoomInfo info) =>
      '${_modeName(info)} ${info.players}/${info.capacity}';

  /// A button for each room, with the tag the host's screen shows.
  Map<String, VoidCallback> _roomButtons() => {
        for (final room in _listings.take(_shownRooms))
          '${room.tag} ${_seats(room.info)}': () => _chooseRoom(room),
      };

  void _chooseRoom(RoomListing room) {
    _listTimer?.cancel();
    setState(() {
      _chosenRoom = room;
      _step = _Step.roomCode;
      _error = null;
      _codeInput.clear();
    });
  }

  Future<void> _knock() async {
    final room = _chosenRoom;
    if (room == null || _busy) {
      return;
    }

    final code = RoomCode.normalize(_codeInput.text);
    if (code.length != RoomCode.length) {
      setState(() => _error = 'A room code has six letters and digits.');
      return;
    }

    final transport = widget.peerTransport();
    late final OnlineSession session;
    session = _guestSession(
        transport,
        () => _knockFailed(session, 'The connection to the host closed.',
            toList: true));
    setState(() {
      _session = session;
      _busy = true;
      _error = null;
      _step = _Step.knocking;
      _knockStatus = 'Knocking on room ${room.tag}…';
    });
    _knockTimer = Timer(
        _knockTimeout,
        () => _knockFailed(
            session, 'The host did not answer.\nCheck the code with the host.',
            toList: false));
    try {
      final ticket = await _lobby.joinRoom(room);
      if (!mounted || _session != session) return;
      _stopWaitingForReply = _lobby.watch(ticket.toGuest,
          (text) => _onRoomReply(session, transport, room, ticket, text));
      await _lobby.sendToRoom(room, ticket, RoomNote.knock(code));
    } on RoomGone {
      _knockFailed(session, 'That room has closed.', toList: true);
    } on RoomBusy {
      _knockFailed(session, 'That room takes no more knocks\nfor a while.',
          toList: true);
    } catch (error) {
      debugPrint('Knocking failed: $error');
      _knockFailed(session, 'Could not reach the room.', toList: false);
    }
  }

  Future<void> _onRoomReply(OnlineSession session, PeerTransport transport,
      RoomListing room, RoomTicket ticket, String text) async {
    if (!mounted || _session != session || _step != _Step.knocking) {
      return;
    }

    switch (RoomNote.decode(text)) {
      case WrongCode():
        _knockFailed(session, 'Wrong code. Check it with the host.',
            toList: false);
      case Full():
        _knockFailed(session, 'That room is full.', toList: true);
      case Offer(:final code):
        _stopReplyWatch();
        setState(() => _knockStatus = 'Connecting to room ${room.tag}…');
        try {
          final sdp = await transport
              .join(OnlineCode.decode(code, OnlineCode.hostType));
          if (!mounted || _session != session) return;
          await _lobby.sendToRoom(room, ticket,
              RoomNote.answer(OnlineCode.encode(sdp, OnlineCode.answerType)));
        } on OtherVersionCode {
          _knockFailed(session, _otherVersion, toList: true);
        } catch (error) {
          debugPrint('Joining the room failed: $error');
          _knockFailed(session, 'Could not reach the host.', toList: false);
        }
      default:
      // A note this game doesn't know: the timeout takes it from here.
    }
  }

  /// Ends a knock, or the room's game it led to, back at the code, or at
  /// the list for a room there is no point knocking on again.
  void _knockFailed(OnlineSession session, String? error,
      {required bool toList}) {
    if (!mounted || _started || _session != session) {
      return;
    }

    _endKnock();
    _closeSession();
    if (toList) {
      _findRooms(error: error);
    } else {
      setState(() {
        _step = _Step.roomCode;
        _busy = false;
        _error = error;
      });
    }
  }

  void _cancelKnock() {
    final session = _session;
    if (session != null) {
      _knockFailed(session, null, toList: false);
    }
  }

  void _endKnock() {
    _knockTimer?.cancel();
    _knockTimer = null;
    _stopReplyWatch();
  }

  void _stopReplyWatch() {
    _stopWaitingForReply?.call();
    _stopWaitingForReply = null;
  }

  /// The answer stays on the screen all the same: the host may not get it.
  Future<void> _mailAnswer(
      OnlineSession session, Uint8List mailbox, String answer) async {
    try {
      await _lobby.send(mailbox, answer);
    } catch (error) {
      debugPrint('Mailing the answer failed: $error');
      return;
    }
    if (mounted && _session == session && _step == _Step.answering) {
      setState(() => _answerMailed = true);
    }
  }

  /// A scanned QR carries either a link (the host's invite) or a raw code
  /// (an answer); the field's content drives the next step just the same.
  void _onScanned(String text) {
    setState(() {
      _scanning = false;
      _codeInput.text = InviteLink.extractCode(text);
    });
    if (_step == _Step.joining) {
      _join();
    } else if (_awaitingAnswer) {
      _acceptAnswer();
    }
  }

  void _onScanError(String error) {
    debugPrint('Scan failed: $error');
    if (!mounted) return;
    setState(() => _scanning = false);
    _fail('The camera did not open.\nAllow it, or paste the code.');
  }

  void _fail(String error) {
    // A failed invite or join may finish after the lobby was left.
    if (!mounted) {
      return;
    }

    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final code = _ownCode;
    // A code on its way to the other player takes the board to itself, so
    // a phone's QR is big enough for the other camera.
    final handingOver = _awaitingAnswer || _step == _Step.answering;
    // Only with a code out, and not while it connects.
    final canAnswer = _awaitingAnswer && code != null && !_busy;
    // What there is to pick from runs down the board; the rest keep a row
    // of buttons under them, as the local game's setup does.
    final picking = _step == _Step.pick || _step == _Step.rooms;

    return GameMenu(
      title: handingOver ? null : _title,
      buttonAxis: picking ? Axis.vertical : Axis.horizontal,
      content: handingOver ? [_handover(code)] : _content(),
      buttons: {
        if (_step == _Step.pick) ...{
          'HOST A GAME': _host,
          'JOIN A GAME': _findRooms,
        },
        if (_step == _Step.rooms) ...{
          ..._roomButtons(),
          'JOIN BY LINK': _joinByLink,
        },
        if (_step == _Step.roomCode) 'ENTER': _knock,
        if (_step == _Step.joining && !_busy) 'JOIN': _join,
        if (_step == _Step.joining && !_busy && _canScan)
          'SCAN QR': _openScanner,
        if (_step == _Step.joining && _scanning) 'CLOSE CAMERA': _closeScanner,
        if (_step == _Step.hosting && !_awaitingAnswer) ...{
          if (!_setup.isFull) 'INVITE': _invite,
          if (!_setup.isFull) 'ADD BOT': _addBot,
          if (_canStart) 'START': _start,
        },
        if (canAnswer) 'CONNECT': _acceptAnswer,
        if (canAnswer && _scanAvailable)
          (_scanning ? 'SHOW QR' : 'SCAN'):
              _scanning ? _closeScanner : _openScanner,
        'BACK': _back,
      },
    );
  }

  String get _title => switch (_step) {
        _Step.rooms => 'JOIN A GAME',
        _Step.joining || _Step.answering => 'JOIN BY LINK',
        _Step.roomCode || _Step.knocking => 'ROOM ${_chosenRoom?.tag ?? ''}',
        _Step.pick || _Step.hosting || _Step.joined => 'ONLINE GAME',
      };

  List<Widget> _content() {
    final room = _chosenRoom;
    final teams = _setup.survival ? const [0] : const [0, 1];
    return [
      ...switch (_step) {
        _Step.hosting => [
            ModeSwitch(mode: _setup.mode, onStep: (_) => _toggleMode()),
            const SizedBox(height: 16),
            RosterPanel(
              roster: _setup.roster,
              myDriver: MatchSetup.hostDriver,
              teams: teams,
              onCycleFighter: _setup.survival
                  ? null
                  : (id) => _edit((setup) => setup.cycledFighter(id)),
              onCycleWeapon: (id) => _edit((setup) => setup.cycledWeapon(id)),
              onMoveTeam: _setup.survival ? null : _moveTeam,
              onRemove: _remove,
              // The host stays in its own game.
              canRemove: (entry) => entry.driver != MatchSetup.hostDriver,
            ),
            const SizedBox(height: 16),
            _RoomPanel(
              door: _door,
              onOpen: _openRoom,
              onClose: () => setState(_door!.close),
            ),
          ],
        _Step.joined => [
            ModeSwitch(mode: _setup.mode),
            const SizedBox(height: 16),
            RosterPanel(
              roster: _setup.roster,
              myDriver: _session?.myDriver ?? '',
              teams: teams,
            ),
          ],
        _Step.rooms => [
            _status(switch (_roomsListed) {
              null => 'Looking for open rooms…',
              false => "No room list here:\njoin by the host's link.",
              true when _listings.isEmpty => 'No rooms are open yet.',
              true => 'Pick a room, then type its code.',
            }),
          ],
        _Step.roomCode when room != null => [
            _status('${_seats(room.info)}\nType the code its host gave you:'),
            const SizedBox(height: 12),
            SizedBox(
              width: 260,
              child: _CodeField(controller: _codeInput, hint: 'Room code'),
            ),
          ],
        _Step.joining => [
            _status(widget.isTouchDevice
                ? 'Paste the link the host sent you,\nor scan its QR.'
                : 'Paste the link the host sent you.'),
            const SizedBox(height: 12),
            SizedBox(
              width: _fieldWidth,
              child: _CodeField(controller: _codeInput, hint: 'Host link'),
            ),
            if (_scanning)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  width: _fieldWidth,
                  height: 240,
                  child: QrScanner(onCode: _onScanned, onError: _onScanError),
                ),
              ),
          ],
        _ => const <Widget>[],
      },
      for (final line in _statusLines())
        Padding(padding: const EdgeInsets.only(top: 12), child: line),
    ];
  }

  static Widget _status(String text) =>
      GameText(text, fontSize: _statusSize, align: TextAlign.center);

  /// This device's code beside what to do with it: the QR, or the camera
  /// that scans the answer to it, on a phone; a box to copy on a desktop.
  Widget _handover(String? code) {
    final hosting = _step == _Step.hosting;
    final touch = widget.isTouchDevice;
    final shown = code == null
        ? null
        : hosting
            // The invite rides as a link the guest's browser opens itself; an
            // answer only travels back to the waiting host, so it stays a
            // bare code.
            ? InviteLink.forCode(code)
            : code;

    final Widget codeView;
    if (_scanning) {
      codeView = SizedBox.square(
        dimension: _QrCard.extent,
        child: QrScanner(onCode: _onScanned, onError: _onScanError),
      );
    } else if (shown == null) {
      // Still being made: the space it takes, so nothing jumps.
      codeView = touch
          ? const SizedBox.square(dimension: _QrCard.extent)
          : const SizedBox(width: _CodeBox.width);
    } else {
      codeView = touch ? _QrCard(data: shown) : _CodeBox(code: shown);
    }

    final String explanation;
    if (hosting) {
      explanation = touch
          ? 'Their phone scans this\n'
              'to join. Their answer\n'
              'comes back by itself,\n'
              'or scan it or paste it:'
          : 'Send this link to\n'
              'the joining player.\n'
              'Their answer comes back\n'
              'by itself, or paste it:';
    } else if (_answerMailed) {
      explanation = touch
          ? 'Sent to the host.\n'
              'If nothing happens,\n'
              "the host's phone scans this."
          : 'Sent to the host.\n'
              'If nothing happens,\n'
              'send this answer back.';
    } else {
      explanation = touch
          ? "The host's phone\nscans this."
          : 'Send this answer\nback to the host.';
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _sideGap,
      children: [
        codeView,
        SizedBox(
          width: _sideWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              _status(explanation),
              if (touch && shown != null)
                TapText(
                  hosting ? 'COPY THE LINK' : 'COPY',
                  fontSize: 12,
                  onTap: () => Clipboard.setData(ClipboardData(text: shown)),
                ),
              if (hosting)
                _CodeField(controller: _codeInput, hint: 'Their answer code'),
              ..._statusLines(),
            ],
          ),
        ),
      ],
    );
  }

  /// What is going on, and what went wrong.
  List<Widget> _statusLines() {
    final waiting = switch (_step) {
      _Step.knocking => _knockStatus,
      _Step.hosting when _busy =>
        _ownCode == null ? 'Making the invite…' : 'Connecting…',
      _Step.joining when _busy => 'Making the answer…',
      _Step.answering => 'Waiting for the host\nto take it…',
      _Step.joined => 'Waiting for the host to start…',
      _ => null,
    };
    final error = _error;
    return [
      if (waiting != null) _status(waiting),
      if (error != null) _status(error),
    ];
  }

  bool get _canStart =>
      _setup.survival ? _setup.roster.isNotEmpty : _setup.canStart;

  /// The host has an invite out, waiting for the guest's answer.
  bool get _awaitingAnswer => _step == _Step.hosting && _invitingId != null;

  bool get _canScan => _scanAvailable && !_scanning;

  void _openScanner() => setState(() => _scanning = true);

  void _closeScanner() => setState(() => _scanning = false);

  /// Duel and back: a survival gathers everyone in one team, the bots
  /// included; a duel without a right team gets one bot to shoot at. A
  /// night fight is for one screen only.
  void _toggleMode() =>
      _edit((setup) => setup.survival ? setup.toDuel() : setup.toSurvival());

  void _addBot() => _edit((setup) =>
      setup.added(MatchSetup.botDriver, team: _setup.survival ? 0 : null));
}

/// The host's room, in a box under the roster: how to open one, or, once
/// it is on the list, its code for the players who find it there. It is as
/// wide as both teams' cards, even under a survival's one column, so its
/// lines don't wrap.
class _RoomPanel extends StatelessWidget {
  static final _width = RosterPanel.widthOf(2);
  static const _textSize = 14.0;

  /// A plain face: the pixel one draws S like 5.
  static const _codeSize = 28.0;

  final RoomDoor? door;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  const _RoomPanel({
    required this.door,
    required this.onOpen,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final room = door?.room;
    final code = door?.code;
    final opening = door?.opening ?? false;
    final open = room != null && code != null;

    return Container(
      width: _width,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: RosterPanel.cardFill,
        border: Border.all(
            color: GameMenu.dimFrameColor, width: RosterPanel.cardFrameWidth),
      ),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (open) ...[
                  GameText('Room ${room.tag} is listed. Its code:',
                      fontSize: _textSize, align: TextAlign.center),
                  GameText(RoomCode.format(code),
                      fontSize: _codeSize,
                      fontFamily: null,
                      align: TextAlign.center),
                  if (door!.hasGuestsComing)
                    const GameText('A player is coming in…',
                        fontSize: _textSize, align: TextAlign.center),
                ] else
                  GameText(
                      opening
                          ? 'Opening the room…'
                          : 'Open a room: players find it\n'
                              'on the list and join by its code.',
                      fontSize: _textSize,
                      align: TextAlign.center),
              ],
            ),
          ),
          if (open)
            CardAction('CLOSE ROOM', onTap: onClose)
          else if (!opening)
            CardAction('OPEN ROOM', onTap: onOpen),
        ],
      ),
    );
  }
}

/// The QR a phone shows the other phone's camera: the invite link, or the
/// answer code.
class _QrCard extends StatelessWidget {
  static const _size = 280.0;
  static const _padding = 8.0;

  /// The card's side, white border included.
  static const extent = _size + 2 * _padding;

  final String data;

  const _QrCard({required this.data});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(_padding),
        color: Colors.white,
        child: QrImageView(
          data: data,
          size: _size,
          backgroundColor: Colors.white,
        ),
      );
}

/// A shown code, selectable and with a copy button.
class _CodeBox extends StatelessWidget {
  static const width = 420.0;

  final String code;

  const _CodeBox({required this.code});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        padding: const EdgeInsets.all(8),
        color: const Color(0x33FFFFFF),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              code,
              maxLines: 6,
              style: GameTextStyle.build(
                  fontSize: 10, fontFamily: null, letterSpacing: 0),
            ),
            TapText(
              'COPY',
              fontSize: 12,
              onTap: () => Clipboard.setData(ClipboardData(text: code)),
            ),
          ],
        ),
      );
}

class _CodeField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;

  const _CodeField({required this.controller, required this.hint});

  @override
  Widget build(BuildContext context) => Material(
        // A text field needs a Material above it, which the game's overlays
        // don't have: an invisible one.
        type: MaterialType.transparency,
        child: TextField(
          controller: controller,
          maxLines: 3,
          style: GameTextStyle.build(
              fontSize: 10, fontFamily: null, letterSpacing: 0),
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: const Color(0x33FFFFFF),
            border: InputBorder.none,
          ),
        ),
      );
}
