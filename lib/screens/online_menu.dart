import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simple_western/interface/game_text_style.dart';
import 'package:simple_western/online/online_code.dart';
import 'package:simple_western/online/peer_transport.dart';
import 'package:simple_western/screens/widgets/game_menu.dart';
import 'package:simple_western/screens/widgets/game_text.dart';

enum _Step {
  /// Choosing between hosting and joining.
  pick,

  /// The offer code is shown; waiting for the guest's answer code.
  hosting,

  /// Waiting for the host's code to be pasted.
  joining,

  /// The answer code is shown; the duel starts when the host takes it.
  joined,
}

/// The online duel lobby. There is no server: the two players swap the
/// codes shown here by hand (a messenger, a call), and the browsers connect
/// to each other directly.
///
/// Hosting shows a code to send to the guest and takes their answer code;
/// joining takes the host's code and shows the answer to send back. Either
/// way [onStart] fires when the channel between the two browsers opens.
class OnlineMenu extends StatefulWidget {
  final void Function(PeerTransport transport,
      {required bool asHost, required int seed}) onStart;
  final VoidCallback onBack;

  const OnlineMenu({required this.onStart, required this.onBack, super.key});

  @override
  State<OnlineMenu> createState() => _OnlineMenuState();
}

class _OnlineMenuState extends State<OnlineMenu> {
  PeerTransport? _transport;
  _Step _step = _Step.pick;

  /// The code this side made, to send to the other player.
  String? _ownCode;
  String? _error;
  bool _busy = false;

  /// Whether the transport went on to a started duel: the lobby goes away
  /// when the duel starts, but the channel stays.
  bool _started = false;

  final _codeInput = TextEditingController();

  @override
  void dispose() {
    if (!_started) {
      _transport?.close();
    }
    _codeInput.dispose();
    super.dispose();
  }

  Future<void> _host() async {
    final transport = PeerTransport();
    final seed = Random().nextInt(1 << 31);
    setState(() {
      _transport = transport;
      _step = _Step.hosting;
      _busy = true;
      _error = null;
    });
    transport.onOpen = () {
      _started = true;
      widget.onStart(transport, asHost: true, seed: seed);
    };
    try {
      final sdp = await transport.host();
      setState(() {
        _ownCode = OnlineCode.encode(sdp, seed: seed);
        _busy = false;
      });
    } catch (_) {
      _fail('Could not create a game. Another browser?');
    }
  }

  Future<void> _join() async {
    final transport = PeerTransport();
    setState(() {
      _transport = transport;
      _busy = true;
      _error = null;
    });
    try {
      final offer = OnlineCode.decode(_codeInput.text);
      transport.onOpen = () {
        _started = true;
        widget.onStart(transport, asHost: false, seed: offer.seed!);
      };
      final sdp = await transport.join(offer.sdp);
      setState(() {
        _ownCode = OnlineCode.encode(sdp);
        _step = _Step.joined;
        _busy = false;
      });
    } on FormatException {
      _fail("That doesn't look like a game code.");
    } catch (_) {
      _fail('Could not reach the host. Another browser?');
    }
  }

  Future<void> _acceptAnswer() async {
    setState(() => _busy = true);
    try {
      await _transport!.accept(OnlineCode.decode(_codeInput.text).sdp);
      // The channel opens on its own now, and onOpen starts the duel.
      setState(() => _busy = false);
    } on FormatException {
      _fail("That doesn't look like a game code.");
    } catch (_) {
      _fail('Could not take the answer. A fresh code?');
    }
  }

  void _fail(String error) => setState(() {
        _busy = false;
        _error = error;
      });

  @override
  Widget build(BuildContext context) => GameMenu(
        title: 'ONLINE DUEL',
        content: [
          GameText(
            'No server: swap the codes with the other player,\n'
            'the browsers connect directly.',
            fontSize: 14,
            align: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (_ownCode != null) ...[
            GameText(
              _step == _Step.hosting
                  ? 'Send this code to the other player:'
                  : 'Send this answer back to the host:',
              fontSize: 14,
            ),
            _CodeBox(code: _ownCode!),
          ],
          if (_step == _Step.hosting || _step == _Step.joining)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                width: 420,
                child: _CodeField(
                  controller: _codeInput,
                  hint: _step == _Step.hosting
                      ? 'Paste the answer code'
                      : 'Paste the host code',
                ),
              ),
            ),
          if (_step == _Step.joined && !_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: GameText('Waiting for the host to connect…', fontSize: 14),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: GameText(_error!, fontSize: 14),
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: GameText('…', fontSize: 14),
            ),
        ],
        buttons: {
          if (_step == _Step.pick) 'HOST A DUEL': _host,
          if (_step == _Step.pick)
            'JOIN A DUEL': () => setState(() => _step = _Step.joining),
          if (_step == _Step.joining) 'GET THE ANSWER CODE': _join,
          if (_step == _Step.hosting && _ownCode != null)
            'CONNECT': _acceptAnswer,
          'BACK': widget.onBack,
        },
      );
}

/// A shown code, selectable for copying and with a copy button.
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
              maxLines: 4,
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

/// A field to paste the other player's code into.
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
