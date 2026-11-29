import 'dart:convert';

/// The codes the two players swap by hand to connect: the session
/// description (with the ICE candidates gathered into it), and in the
/// host's offer the seed both sides build the arena from, so they see the
/// same map, plants and decals.
class OnlineCode {
  /// The host's offer carries the arena seed; the guest's answer doesn't
  /// need one.
  static String encode(String sdp, {int? seed}) =>
      base64Url.encode(utf8.encode(jsonEncode({
        'v': 1,
        'sdp': sdp,
        if (seed != null) 'seed': seed,
      })));

  /// Reads a code back. Throws [FormatException] on anything that is not
  /// a code this game made.
  static ({String sdp, int? seed}) decode(String code) {
    try {
      final decoded = jsonDecode(utf8.decode(base64Url.decode(code.trim())));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('not a game code');
      }
      final sdp = decoded['sdp'];
      if (sdp is! String || !sdp.startsWith('v=0')) {
        throw const FormatException('no session description in the code');
      }
      final seed = decoded['seed'];
      return (sdp: sdp, seed: seed is int ? seed : null);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('not a game code');
    }
  }
}
