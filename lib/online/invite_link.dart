import 'invite_link_stub.dart' if (dart.library.js_util) 'invite_link_web.dart'
    as impl;

/// The `…/#join=CODE` links the host shares. The code rides in the
/// fragment, so it never reaches a server and survives messengers. On
/// phones the same link is the QR's content: any camera app opens it.
class InviteLink {
  static const _marker = 'join=';

  static String forCode(String code) =>
      Uri.base.replace(fragment: '$_marker$code').toString();

  /// The code a pasted or scanned text carries: a link's, or the text
  /// itself. Both go into the lobby's fields, so a mangled paste still works.
  static String extractCode(String text) {
    final trimmed = text.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.fragment.startsWith(_marker)) {
      return uri.fragment.substring(_marker.length);
    }
    return trimmed;
  }

  /// The code the page itself was opened with, if it came in by a link.
  /// Web only; native builds always see none.
  static String? get pendingCode => impl.peekPendingJoinCode();

  /// Like [pendingCode], but the code goes away with the read, so a lobby
  /// reopened later doesn't join again.
  static String? takePendingCode() => impl.takePendingJoinCode();
}
