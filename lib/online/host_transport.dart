import 'host_transport_stub.dart'
    if (dart.library.js_util) 'host_transport_web.dart';

/// The host's end of the star: one serverless WebRTC data channel to each
/// guest's browser. The session codes the players swap by hand stand in for
/// signaling; every guest swaps codes with the host alone.
abstract class HostTransport {
  factory HostTransport() => createHostTransport();

  /// Where incoming messages and news of the channels go, tagged with the
  /// guest's id. Settable, so the match can take them over from the lobby
  /// once it starts.
  set onPeerMessage(void Function(int id, String message)? handler);
  set onPeerOpen(void Function(int id)? handler);
  set onPeerClose(void Function(int id)? handler);

  /// Creates an offer for the guest [id] and resolves with its session
  /// description once the ICE candidates are gathered into it. The channel
  /// opens after the guest answers and [accept] gets the answer.
  Future<String> invite(int id);

  /// Lets the host take the guest's [answerSdp]. The channel opens shortly
  /// after.
  Future<void> accept(int id, String answerSdp);

  /// Sends [message] to the guest [id]. Messages sent before the channel
  /// opens are dropped.
  void sendTo(int id, String message);

  void closePeer(int id);

  /// Closes every channel, open or still connecting.
  void close();
}
