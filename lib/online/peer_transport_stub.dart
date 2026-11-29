import 'peer_transport.dart';

/// Online play needs a browser's WebRTC; everywhere else the menu doesn't
/// offer it, so this is never constructed there.
PeerTransport createPeerTransport() =>
    throw UnsupportedError('Online games run in a browser');
