import 'peer_transport_stub.dart'
    if (dart.library.js_util) 'peer_transport_web.dart';

/// One end of a serverless WebRTC data channel to the other player's
/// browser. The session codes the players swap by hand stand in for
/// signaling.
abstract class PeerTransport {
  factory PeerTransport() => createPeerTransport();

  /// Where incoming messages and news of the channel go. Settable, so the
  /// match can take them over from the lobby once it starts.
  set onMessage(void Function(String message)? handler);
  set onOpen(void Function()? handler);
  set onClose(void Function()? handler);

  /// Creates an offer and resolves with its session description once the
  /// ICE candidates are gathered into it. The channel opens after the guest
  /// answers and [accept] gets the answer.
  Future<String> host();

  /// Answers the host's [offerSdp] and resolves with the answer's session
  /// description to hand back to the host.
  Future<String> join(String offerSdp);

  /// Lets the host take the guest's [answerSdp]. The channel opens shortly
  /// after.
  Future<void> accept(String answerSdp);

  /// Sends [message] to the other player. Messages sent before the channel
  /// opens are dropped.
  void send(String message);

  void close();
}
