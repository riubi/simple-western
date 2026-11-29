import 'host_transport_stub.dart'
    if (dart.library.js_util) 'host_transport_web.dart';

/// The host's end of the star: one serverless WebRTC data channel to each
/// guest's browser. Every guest swaps the session codes with the host alone.
abstract class HostTransport {
  factory HostTransport() => createHostTransport();

  /// Settable, so the match can take them over from the lobby once it
  /// starts.
  set onPeerMessage(void Function(int id, String message)? handler);
  set onPeerOpen(void Function(int id)? handler);
  set onPeerClose(void Function(int id)? handler);

  /// Creates an offer for the guest [id] and resolves with its session
  /// description once the ICE candidates are gathered into it.
  Future<String> invite(int id);

  /// Lets the host take the guest's [answerSdp]. The channel opens shortly
  /// after.
  Future<void> accept(int id, String answerSdp);

  /// Messages sent before the channel opens are dropped.
  void sendTo(int id, String message);

  void closePeer(int id);

  void close();
}
