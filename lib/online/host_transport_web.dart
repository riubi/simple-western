import 'dart:js_interop';

import 'host_transport.dart';

@JS('swOnlineHost')
external JSPromise<JSString> _jsHost(JSString peerId, JSFunction onOpen,
    JSFunction onMessage, JSFunction onClose);

@JS('swOnlineAccept')
external JSPromise<JSAny?> _jsAccept(JSString peerId, JSString answerSdp);

@JS('swOnlineSend')
external void _jsSend(JSString peerId, JSString message);

@JS('swOnlineClosePeer')
external void _jsClosePeer(JSString peerId);

@JS('swOnlineClose')
external void _jsClose();

HostTransport createHostTransport() => _WebHostTransport();

/// Talks to web/online.js, which keeps one RTCPeerConnection per guest.
/// The JS side gets stable callbacks that forward to the current handlers,
/// so the match can take over from the lobby without reconnecting.
class _WebHostTransport implements HostTransport {
  void Function(int)? _onPeerOpen;
  void Function(int, String)? _onPeerMessage;
  void Function(int)? _onPeerClose;

  @override
  set onPeerOpen(void Function(int id)? handler) => _onPeerOpen = handler;

  @override
  set onPeerMessage(void Function(int id, String message)? handler) =>
      _onPeerMessage = handler;

  @override
  set onPeerClose(void Function(int id)? handler) => _onPeerClose = handler;

  @override
  Future<String> invite(int id) async => (await _jsHost(
        '$id'.toJS,
        (() => _onPeerOpen?.call(id)).toJS,
        ((JSAny? message) =>
            _onPeerMessage?.call(id, (message as JSString).toDart)).toJS,
        (() => _onPeerClose?.call(id)).toJS,
      ).toDart)
          .toDart;

  @override
  Future<void> accept(int id, String answerSdp) =>
      _jsAccept('$id'.toJS, answerSdp.toJS).toDart.then((_) {});

  @override
  void sendTo(int id, String message) => _jsSend('$id'.toJS, message.toJS);

  @override
  void closePeer(int id) => _jsClosePeer('$id'.toJS);

  @override
  void close() => _jsClose();
}
