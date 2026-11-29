import 'dart:convert';

/// The codes the players swap by hand instead of signaling: a session
/// description with the ICE candidates gathered into it.
class OnlineCode {
  static String encode(String sdp) =>
      base64Url.encode(utf8.encode(jsonEncode({'v': 1, 'sdp': sdp})));

  /// Throws [FormatException] on anything that is not a code this game made.
  static String decode(String code) {
    try {
      final decoded = jsonDecode(utf8.decode(base64Url.decode(code.trim())));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('not a game code');
      }
      final sdp = decoded['sdp'];
      if (sdp is! String || !sdp.startsWith('v=0')) {
        throw const FormatException('no session description in the code');
      }
      return sdp;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('not a game code');
    }
  }
}
