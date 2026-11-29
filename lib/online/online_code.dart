import 'dart:convert';

/// The codes the players swap by hand instead of signaling: a session
/// description with the ICE candidates gathered into it.
class OnlineCode {
  /// The host's offer, and a guest's answer: the type lets each side call
  /// out a code pasted on the wrong one, instead of failing deep in WebRTC.
  static const hostType = 'h';
  static const answerType = 'a';

  static String encode(String sdp, String type) => base64Url
      .encode(utf8.encode(jsonEncode({'v': 1, 't': type, 'sdp': sdp})));

  /// Throws [FormatException] on anything that is not a code this game
  /// made, or a code of a type other than [expectedType].
  static String decode(String code, String expectedType) {
    try {
      final decoded = jsonDecode(utf8.decode(base64Url.decode(code.trim())));
      if (decoded is Map<String, dynamic> &&
          decoded['v'] == 1 &&
          decoded['t'] == expectedType &&
          decoded['sdp'] is String) {
        return decoded['sdp'] as String;
      }
    } on Object {
      // Fall through to the throw below.
    }
    throw const FormatException('Not a game code');
  }
}
