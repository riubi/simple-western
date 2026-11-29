import 'dart:js_interop';

import 'peer_transport.dart';

@JS('swOnlineJoin')
external JSPromise<JSString> _jsJoin(JSString offerSdp, JSFunction onOpen,
    JSFunction onMessage, JSFunction onClose);

@JS('swOnlineSend')
external void _jsSend(JSString peerId, JSString message);

@JS('swOnlineClose')
external void _jsClose();

PeerTransport createPeerTransport() => _WebPeerTransport();

/// Talks to web/online.js, which wraps the browser's RTCPeerConnection.
/// The JS side gets stable callbacks that forward to the current handlers,
/// so the match can take over from the lobby without reconnecting.
class _WebPeerTransport implements PeerTransport {
  /// The guest's one channel goes to the host.
  static const _hostId = 'h';

  void Function()? _onOpen;
  void Function(String)? _onMessage;
  void Function()? _onClose;

  @override
  set onOpen(void Function()? handler) => _onOpen = handler;

  @override
  set onMessage(void Function(String message)? handler) => _onMessage = handler;

  @override
  set onClose(void Function()? handler) => _onClose = handler;

  @override
  Future<String> join(String offerSdp) async => (await _jsJoin(
        offerSdp.toJS,
        (() => _onOpen?.call()).toJS,
        ((JSAny? message) => _onMessage?.call((message as JSString).toDart))
            .toJS,
        (() => _onClose?.call()).toJS,
      ).toDart)
          .toDart;

  @override
  void send(String message) => _jsSend(_hostId.toJS, message.toJS);

  @override
  void close() => _jsClose();
}
