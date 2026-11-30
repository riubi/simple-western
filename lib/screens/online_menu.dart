import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:simple_western/config/player_animation_set.dart';
import 'package:simple_western/interface/game_text_style.dart';
import 'package:simple_western/online/host_transport.dart';
import 'package:simple_western/online/invite_link.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/online_session.dart';
import 'package:simple_western/online/peer_transport.dart';
import 'package:simple_western/online/qr_scan.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';
import 'package:simple_western/screens/widgets/mode_switch.dart';
import 'package:simple_western/screens/widgets/qr_scanner.dart';
import 'package:simple_western/screens/widgets/roster_panel.dart';

enum _Step { pick, hosting, joining, joined }

/// The online game lobby. There is no server: on desktops the players swap
/// invite links and answer codes by hand, on phones the camera scans them
/// from the other screen. The browsers connect to each other directly.
/// The host is the centre of the star: every guest swaps codes with it
/// alone, and it relays the gameplay messages between the guests.
class OnlineMenu extends StatefulWidget {
  /// Phones and tablets get the QR flow; desktops get links and codes.
  final bool isTouchDevice;
  final void Function(OnlineSession session, MatchSetup setup) onStart;
  final VoidCallback onBack;

  const OnlineMenu({
    required this.isTouchDevice,
    required this.onStart,
    required this.onBack,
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

  OnlineSession? _session;

  /// Host only: the invites go through it, the session routes the rest.
  HostTransport? _hostTransport;
  int _nextPeerId = 1;

  /// Which guest holds which roster entry, so a leaving guest's slot goes.
  final Map<int, int> _peerEntries = {};

  /// One invite at a time.
  int? _invitingId;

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
    if (!_started) {
      _session?.close();
    }
    _codeInput.dispose();
    super.dispose();
  }

  void _host() {
    final transport = HostTransport();
    final session = OnlineSession.host(transport);
    session.onPeerOpen = _onPeerOpen;
    session.onPeerClose = _onPeerClose;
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
      if (!mounted) return;
      setState(() {
        _ownCode = OnlineCode.encode(sdp, OnlineCode.hostType);
        _busy = false;
      });
    } catch (error) {
      debugPrint('Invite failed: $error');
      _fail('Could not create an invite. Another browser?');
    }
  }

  Future<void> _acceptAnswer() async {
    setState(() => _busy = true);
    try {
      await _hostTransport!.accept(
          _invitingId!,
          OnlineCode.decode(
              InviteLink.extractCode(_codeInput.text), OnlineCode.answerType));
      // Stays busy: onPeerOpen fills the slot when the channel opens.
      if (!mounted) return;
      setState(() => _error = null);
    } on OtherVersionCode {
      _fail(_otherVersion);
    } on FormatException {
      _fail("That's a code of the other side, or no code at all.");
    } catch (error) {
      debugPrint('Accept failed: $error');
      _fail('Could not take the answer. A fresh invite?');
    }
  }

  void _onPeerOpen(int id) {
    // The lobby may be gone already: a guest whose invite was still open
    // when the host started connects to a match it isn't in.
    if (!mounted || _started) {
      return;
    }

    // The lobby filled up before this guest came in.
    if (_setup.isFull) {
      _hostTransport!.closePeer(id);
      return;
    }

    setState(() {
      _invitingId = null;
      _ownCode = null;
      _busy = false;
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

    // A guest never came in on this invite: the answer didn't connect.
    final connecting = _invitingId == id;
    setState(() {
      final entryId = _peerEntries.remove(id);
      if (entryId != null) {
        _setup = _setup.removed(entryId);
      }
      if (connecting) {
        _invitingId = null;
        _ownCode = null;
        _busy = false;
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
    if (entry.driver == MatchSetup.botDriver) {
      _edit((setup) => setup.removed(id));
    } else {
      // The peer's close takes its slot away and tells the rest.
      _hostTransport!.closePeer(int.parse(entry.driver));
    }
  }

  void _moveTeam(int id) => _edit((setup) => setup.movedToOtherTeam(id));

  void _broadcastRoster() => _session!.send(OnlineMessage.encodeRoster(_setup));

  void _start() {
    final setup = _setup.withSeed(Random().nextInt(1 << 31));
    _session!.send(OnlineMessage.encodeStart(setup));
    _started = true;
    widget.onStart(_session!, setup);
  }

  Future<void> _join() async {
    final transport = PeerTransport();
    final session = OnlineSession.guest(transport);
    session.onMessage = (message) {
      switch (message) {
        case RosterMessage(:final setup):
          setState(() => _setup = setup);
        case StartMessage(:final setup):
          _started = true;
          widget.onStart(session, setup);
        default:
      }
    };
    session.onClosed = () {
      // The channel is gone before the match started: let a fresh code in.
      if (!mounted || _started) {
        return;
      }
      setState(() {
        _step = _Step.joining;
        _ownCode = null;
        _busy = false;
        _error = 'The host is gone. A fresh code?';
      });
    };

    setState(() {
      _session = session;
      _busy = true;
      _error = null;
    });
    try {
      final sdp = await transport.join(OnlineCode.decode(
          InviteLink.extractCode(_codeInput.text), OnlineCode.hostType));
      if (!mounted) return;
      setState(() {
        _ownCode = OnlineCode.encode(sdp, OnlineCode.answerType);
        _step = _Step.joined;
        _busy = false;
      });
    } on OtherVersionCode {
      _fail(_otherVersion);
    } on FormatException {
      _fail("That's a code of the other side, or no code at all.");
    } catch (error) {
      debugPrint('Join failed: $error');
      _fail('Could not reach the host. Another browser?');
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
    _fail('The camera did not open. Allow it, or paste the code.');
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
  Widget build(BuildContext context) => GameMenu(
        title: 'ONLINE GAME',
        content: [
          const GameText(
            'No server: swap the codes with the other players,\n'
            'the browsers connect directly.',
            fontSize: 14,
            align: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (_step == _Step.hosting) ...[
            ModeSwitch(survival: _setup.survival, onToggle: _toggleMode),
            const SizedBox(height: 16),
            RosterPanel(
              roster: _setup.roster,
              myDriver: MatchSetup.hostDriver,
              teams: _setup.survival ? const [0] : const [0, 1],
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
          ],
          if (_step == _Step.joined) ...[
            ModeSwitch(survival: _setup.survival),
            const SizedBox(height: 16),
            RosterPanel(
              roster: _setup.roster,
              myDriver: _session?.myDriver ?? '',
              teams: _setup.survival ? const [0] : const [0, 1],
            ),
            const SizedBox(height: 16),
          ],
          if (_ownCode != null)
            _CodeShare(
              hosting: _step == _Step.hosting,
              isTouchDevice: widget.isTouchDevice,
              code: _shownCode(),
            ),
          if (_invitingId != null || _step == _Step.joining)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                width: 420,
                child: _CodeField(
                  controller: _codeInput,
                  hint: _step == _Step.hosting
                      ? 'Paste their answer code'
                      : 'Paste the host link or code',
                ),
              ),
            ),
          if (_scanning)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                width: 420,
                height: 240,
                child: QrScanner(onCode: _onScanned, onError: _onScanError),
              ),
            ),
          if (_step == _Step.joined && !_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: GameText('Waiting for the host to start…', fontSize: 14),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: GameText(_error!, fontSize: 14, align: TextAlign.center),
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: GameText('…', fontSize: 14),
            ),
        ],
        buttons: {
          if (_step == _Step.pick) 'HOST A GAME': _host,
          if (_step == _Step.pick)
            'JOIN A GAME': () => setState(() => _step = _Step.joining),
          if (_step == _Step.joining) 'GET THE ANSWER CODE': _join,
          if (_step == _Step.joining && _canScan)
            'SCAN THE HOST CODE': _openScanner,
          if (_step == _Step.hosting && _invitingId == null && !_setup.isFull)
            'INVITE A PLAYER': _invite,
          if (_awaitingAnswer && _ownCode != null && !_busy)
            'CONNECT': _acceptAnswer,
          if (_awaitingAnswer && _canScan) 'SCAN THEIR ANSWER': _openScanner,
          if (_scanning) 'CLOSE THE CAMERA': _closeScanner,
          if (_step == _Step.hosting && !_setup.isFull) 'ADD BOT': _addBot,
          if (_step == _Step.hosting && _canStart) 'START': _start,
          'BACK': widget.onBack,
        },
      );

  /// The invite rides as a link the guest's browser opens itself; an answer
  /// only travels back to the waiting host, so it stays a bare code.
  String _shownCode() =>
      _step == _Step.hosting ? InviteLink.forCode(_ownCode!) : _ownCode!;

  bool get _canStart =>
      _setup.survival ? _setup.roster.isNotEmpty : _setup.canStart;

  /// The host has an invite out, waiting for the guest's answer.
  bool get _awaitingAnswer => _step == _Step.hosting && _invitingId != null;

  bool get _canScan => _scanAvailable && !_scanning;

  void _openScanner() => setState(() => _scanning = true);

  void _closeScanner() => setState(() => _scanning = false);

  /// Duel and back: a survival gathers everyone in one team, the bots
  /// included; a duel without a right team gets one bot to shoot at.
  void _toggleMode() =>
      _edit((setup) => setup.survival ? setup.toDuel() : setup.toSurvival());

  void _addBot() => _edit((setup) =>
      setup.added(MatchSetup.botDriver, team: _setup.survival ? 0 : null));
}

/// What a code looks like on its way to the other player: on a phone a QR
/// the other camera scans, with a copy button under it; on a desktop a
/// selectable box to paste from.
class _CodeShare extends StatelessWidget {
  /// The host's code is the invite, the guest's the answer.
  final bool hosting;
  final bool isTouchDevice;
  final String code;

  const _CodeShare({
    required this.hosting,
    required this.isTouchDevice,
    required this.code,
  });

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GameText(
            hosting
                ? (isTouchDevice
                    ? 'Their phone scans this to join:'
                    : 'Send this link to the joining player:')
                : (isTouchDevice
                    ? "The host's phone scans this:"
                    : 'Send this answer back to the host:'),
            fontSize: 14,
          ),
          if (isTouchDevice) ...[
            _QrCard(data: code),
            TapText(
              hosting ? 'COPY THE LINK' : 'COPY',
              fontSize: 12,
              onTap: () => Clipboard.setData(ClipboardData(text: code)),
            ),
          ] else
            _CodeBox(code: code),
        ],
      );
}

/// The QR a phone shows the other phone's camera: the invite link, or the
/// answer code.
class _QrCard extends StatelessWidget {
  final String data;

  const _QrCard({required this.data});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(8),
        color: Colors.white,
        child: QrImageView(
          data: data,
          size: 200,
          backgroundColor: Colors.white,
        ),
      );
}

/// A shown code, selectable and with a copy button.
class _CodeBox extends StatelessWidget {
  final String code;

  const _CodeBox({required this.code});

  @override
  Widget build(BuildContext context) => Container(
        width: 420,
        margin: const EdgeInsets.only(top: 8),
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
  Widget build(BuildContext context) => TextField(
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
      );
}
