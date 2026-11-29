import 'package:simple_western/online/host_transport.dart';
import 'package:simple_western/online/match_setup.dart';
import 'package:simple_western/online/online_message.dart';
import 'package:simple_western/online/peer_transport.dart';

/// One device's place in the online star. The host holds a channel to every
/// guest and relays their gameplay messages between them; a guest holds its
/// one channel to the host. Either way the session hands the decoded
/// messages to [onMessage] and sends this device's own through [send].
class OnlineSession {
  final HostTransport? _host;
  final PeerTransport? _guest;

  /// The host's open guests.
  final Set<int> _peers = {};

  String _myDriver;

  OnlineSession.host(HostTransport transport)
      : _host = transport,
        _guest = null,
        _myDriver = MatchSetup.hostDriver {
    transport.onPeerMessage = _onHostPeerMessage;
    transport.onPeerOpen = (id) {
      _peers.add(id);
      // The guest learns its id, so it knows which roster entry is its own.
      transport.sendTo(id, OnlineMessage.encodeHello(id));
      onPeerOpen?.call(id);
    };
    transport.onPeerClose = (id) {
      _peers.remove(id);
      onPeerClose?.call(id);
    };
  }

  OnlineSession.guest(PeerTransport transport)
      : _host = null,
        _guest = transport,
        _myDriver = '' {
    transport.onMessage = (text) {
      final message = OnlineMessage.decode(text);
      if (message is HelloMessage) {
        _myDriver = '${message.peerId}';
      } else if (message != null) {
        onMessage?.call(message);
      }
    };
    transport.onClose = () => onClosed?.call();
  }

  /// Where the decoded messages go: the lobby first, the match once it
  /// starts. The host's guests' messages arrive here too, already relayed
  /// to the other guests.
  void Function(OnlineMessage message)? onMessage;

  /// Host only: a guest's channel opened or closed.
  void Function(int id)? onPeerOpen;
  void Function(int id)? onPeerClose;

  /// Guest only: the channel to the host closed, so the game is over.
  void Function()? onClosed;

  bool get isHost => _host != null;

  /// This device's driver tag in the roster: [MatchSetup.hostDriver] for
  /// the host, the peer id the host told the guest otherwise. Empty until
  /// the hello arrives.
  String get myDriver => _myDriver;

  /// Sends an encoded message: the host to every guest, a guest to the
  /// host.
  void send(String encoded) {
    final host = _host;
    if (host != null) {
      for (final id in _peers) {
        host.sendTo(id, encoded);
      }
    } else {
      _guest?.send(encoded);
    }
  }

  /// Host only: sends an encoded message to one guest.
  void sendTo(int id, String encoded) => _host?.sendTo(id, encoded);

  void close() {
    _host?.close();
    _guest?.close();
  }

  void _onHostPeerMessage(int id, String text) {
    final message = OnlineMessage.decode(text);
    if (message == null) {
      return;
    }

    // Gameplay messages go on to the other guests untouched, so everyone's
    // screen sees every player. Session messages are for the host alone.
    if (message is StatesMessage ||
        message is PositionMessage ||
        message is HpMessage) {
      final host = _host!;
      for (final other in _peers) {
        if (other != id) {
          host.sendTo(other, text);
        }
      }
    }
    onMessage?.call(message);
  }
}
