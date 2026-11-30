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

/// A guest goes from [joining], pasting or scanning the host's code, to
/// [answering], showing its answer back, to [joined] once the host lets it
/// in.
enum _Step { pick, hosting, joining, answering, joined }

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

  /// Where the connections come from: the browser's, or a test's.
  final HostTransport Function() hostTransport;
  final PeerTransport Function() peerTransport;

  const OnlineMenu({
    required this.isTouchDevice,
    required this.onStart,
    required this.onBack,
    this.hostTransport = HostTransport.new,
    this.peerTransport = PeerTransport.new,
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

  /// The handover's column beside the code.
  static const _sideWidth = 360.0;
  static const _sideGap = 24.0;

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
    final transport = widget.hostTransport();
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
      // Taken back while it was being made.
      if (!mounted || _invitingId != id) return;
      setState(() {
        _ownCode = OnlineCode.encode(sdp, OnlineCode.hostType);
        _busy = false;
      });
    } catch (error) {
      debugPrint('Invite failed: $error');
      if (mounted && _invitingId == id) {
        _dropInvite(error: 'Could not create an invite. Another browser?');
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
    // Only the invite out lets a guest in: one that opens after it was
    // taken back, or after the match started without it, has no place.
    if (!mounted || _started || _invitingId != id) {
      _hostTransport?.closePeer(id);
      return;
    }

    if (_setup.isFull) {
      _dropInvite(error: 'The game is full.');
      return;
    }

    setState(() {
      _invitingId = null;
      _ownCode = null;
      _busy = false;
      _scanning = false;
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
    final entryId = _peerEntries.remove(id);
    // Already gone: an invite taken back, or a guest let go.
    if (!connecting && entryId == null) {
      return;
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

  void _broadcastRoster() => _session!.send(OnlineMessage.encodeRoster(_setup));

  void _start() {
    final setup = _setup.withSeed(Random().nextInt(1 << 31));
    _session!.send(OnlineMessage.encodeStart(setup));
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
    final session = OnlineSession.guest(transport);
    session.onMessage = (message) {
      if (!mounted || _session != session) {
        return;
      }

      switch (message) {
        case RosterMessage(:final setup):
          // The first roster says the host let this guest in: the answer
          // has done its job.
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
      // connection's: the second would wipe a code pasted since.
      session.onClosed = null;
      // The channel is gone before the match started: let a fresh code in.
      if (!mounted || _started || _session != session) {
        return;
      }

      setState(() {
        _step = _Step.joining;
        _ownCode = null;
        _busy = false;
        _codeInput.clear();
        _error = 'The connection to the host closed.\nAsk for a fresh invite.';
      });
    };

    setState(() {
      _session = session;
      _busy = true;
      _error = null;
      // The code is in the field now: the answer takes the camera's place.
      _scanning = false;
    });
    void fail(String error) {
      if (_session == session) {
        _fail(error);
      }
    }

    try {
      final sdp = await transport.join(OnlineCode.decode(
          InviteLink.extractCode(_codeInput.text), OnlineCode.hostType));
      if (!mounted || _session != session) return;
      setState(() {
        _ownCode = OnlineCode.encode(sdp, OnlineCode.answerType);
        _step = _Step.answering;
        _busy = false;
      });
    } on OtherVersionCode {
      fail(_otherVersion);
    } on FormatException {
      fail(_notACode);
    } catch (error) {
      debugPrint('Join failed: $error');
      fail('Could not reach the host. Another browser?');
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

    return GameMenu(
      title: handingOver ? null : 'ONLINE GAME',
      buttonAxis: handingOver ? Axis.horizontal : Axis.vertical,
      content: handingOver
          ? [_handover(code)]
          : [
              const GameText(
                'No server: swap the codes with the other players,\n'
                'the browsers connect directly.',
                fontSize: _statusSize,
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
                  onCycleWeapon: (id) =>
                      _edit((setup) => setup.cycledWeapon(id)),
                  onMoveTeam: _setup.survival ? null : _moveTeam,
                  onRemove: _remove,
                  // The host stays in its own game.
                  canRemove: (entry) => entry.driver != MatchSetup.hostDriver,
                ),
              ],
              if (_step == _Step.joined) ...[
                ModeSwitch(survival: _setup.survival),
                const SizedBox(height: 16),
                RosterPanel(
                  roster: _setup.roster,
                  myDriver: _session?.myDriver ?? '',
                  teams: _setup.survival ? const [0] : const [0, 1],
                ),
              ],
              if (_step == _Step.joining)
                SizedBox(
                  width: 420,
                  child: _CodeField(
                    controller: _codeInput,
                    hint: 'Paste the host link or code',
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
              for (final line in _statusLines())
                Padding(padding: const EdgeInsets.only(top: 12), child: line),
            ],
      buttons: {
        if (_step == _Step.pick) 'HOST A GAME': _host,
        if (_step == _Step.pick)
          'JOIN A GAME': () => setState(() => _step = _Step.joining),
        if (_step == _Step.joining && !_busy) 'GET THE ANSWER CODE': _join,
        if (_step == _Step.joining && !_busy && _canScan)
          'SCAN THE HOST CODE': _openScanner,
        if (_step == _Step.joining && _scanning)
          'CLOSE THE CAMERA': _closeScanner,
        if (_step == _Step.hosting && !_awaitingAnswer) ...{
          if (!_setup.isFull) 'INVITE A PLAYER': _invite,
          if (!_setup.isFull) 'ADD BOT': _addBot,
          if (_canStart) 'START': _start,
        },
        // A row of them under the code: the labels stay short.
        if (canAnswer) 'CONNECT': _acceptAnswer,
        if (canAnswer && _scanAvailable)
          (_scanning ? 'SHOW QR' : 'SCAN'):
              _scanning ? _closeScanner : _openScanner,
        // An invite nobody answers is taken back, not the whole lobby.
        'BACK': _awaitingAnswer ? _dropInvite : widget.onBack,
      },
    );
  }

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
              'to join. Then scan\n'
              'their answer, or paste it:'
          : 'Send this link to\n'
              'the joining player,\n'
              'then paste their answer:';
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
              GameText(explanation,
                  fontSize: _statusSize, align: TextAlign.center),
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
      _Step.hosting when _busy =>
        _ownCode == null ? 'Making the invite…' : 'Connecting…',
      _Step.joining when _busy => 'Making the answer…',
      _Step.answering => 'Waiting for the host\nto take it…',
      _Step.joined => 'Waiting for the host to start…',
      _ => null,
    };
    final error = _error;
    return [
      if (waiting != null)
        GameText(waiting, fontSize: _statusSize, align: TextAlign.center),
      if (error != null)
        GameText(error, fontSize: _statusSize, align: TextAlign.center),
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
  /// included; a duel without a right team gets one bot to shoot at.
  void _toggleMode() =>
      _edit((setup) => setup.survival ? setup.toDuel() : setup.toSurvival());

  void _addBot() => _edit((setup) =>
      setup.added(MatchSetup.botDriver, team: _setup.survival ? 0 : null));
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
