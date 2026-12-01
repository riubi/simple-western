import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:simple_western/online/online_message.dart';

/// A code another version of the game made. Versions play online by other
/// rules, so their players can't meet.
class OtherVersionCode extends FormatException {
  const OtherVersionCode() : super('A code of another version');
}

/// The codes the players swap instead of signaling: a session description
/// with the ICE candidates gathered into it. A phone shows its code as a
/// QR, so it has to be short: the packed form keeps only what a rebuild
/// of the session description needs — the ICE credentials, the DTLS
/// fingerprint and the candidates — and fits a scanable QR.
///
/// A code carries the [OnlineMessage.protocol] it was made for, so a code
/// from another version of the game, such as one an old copy cached on a
/// phone made, is turned away before the browsers connect.
///
/// A host's code may also carry the secret of the mailbox its guest's
/// answer comes back through (see Mailbox). It rides after everything else,
/// where copies made before it stop reading, so they still take the code
/// and swap the answer by hand.
class OnlineCode {
  /// The host's offer, and a guest's answer: the type lets each side call
  /// out a code pasted on the wrong one, instead of failing deep in WebRTC.
  static const hostType = 'h';
  static const answerType = 'a';

  /// A packed code starts with this byte, and so does the version of the
  /// JSON one, a base64url'd JSON for an SDP the packer doesn't know. The
  /// versions before the protocol made packed codes of format 2 and JSON
  /// ones of version 1.
  static const _format = 3;
  static const _packedBeforeProtocol = 2;
  static const _jsonBeforeProtocol = 1;

  /// Marks the mailbox secret after the candidates of a packed code.
  static const _mailboxTag = 0x6D;

  static String encode(String sdp, String type, {Uint8List? mailbox}) {
    try {
      return base64Url.encode(_pack(sdp, type, mailbox));
    } on Object catch (error) {
      // An SDP with a shape the packer doesn't know still works as JSON.
      debugPrint('Code packing fell back to JSON: $error');
      return base64Url.encode(utf8.encode(jsonEncode({
        'v': _format,
        'p': OnlineMessage.protocol,
        't': type,
        'sdp': sdp,
        if (mailbox != null) 'm': base64Url.encode(mailbox),
      })));
    }
  }

  /// The session description a code carries; see [read].
  static String decode(String code, String expectedType) =>
      read(code, expectedType).sdp;

  /// The session description a code carries, and its mailbox secret if it
  /// has one.
  ///
  /// Throws [OtherVersionCode] on a code another version of the game made,
  /// and [FormatException] on anything else that is not a code this game
  /// made, or a code of a type other than [expectedType].
  static ({String sdp, Uint8List? mailbox}) read(
      String code, String expectedType) {
    try {
      return _decode(code.trim(), expectedType);
    } on FormatException {
      rethrow;
    } on Object {
      // A broken code reads past its end.
      throw const FormatException('Not a game code');
    }
  }

  static ({String sdp, Uint8List? mailbox}) _decode(
      String code, String expectedType) {
    final bytes = base64Url.decode(code);
    if (bytes.length > 1 && bytes[0] == _format) {
      _checkProtocol(bytes[1]);
      return _unpack(bytes, expectedType);
    }
    if (bytes.length > 1 &&
        bytes[0] == _packedBeforeProtocol &&
        _isType(bytes[1])) {
      throw const OtherVersionCode();
    }

    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Not a game code');
    }
    if (decoded['v'] == _jsonBeforeProtocol) {
      throw const OtherVersionCode();
    }
    final sdp = decoded['sdp'];
    if (decoded['v'] != _format || sdp is! String) {
      throw const FormatException('Not a game code');
    }
    _checkProtocol(decoded['p']);
    if (decoded['t'] != expectedType) {
      throw const FormatException('A code of the other side');
    }
    final mailbox = decoded['m'];
    return (
      sdp: sdp,
      mailbox: mailbox is String ? base64Url.decode(mailbox) : null,
    );
  }

  static bool _isType(int byte) =>
      byte == hostType.codeUnitAt(0) || byte == answerType.codeUnitAt(0);

  static void _checkProtocol(Object? protocol) {
    if (protocol != OnlineMessage.protocol) {
      throw const OtherVersionCode();
    }
  }

  // The packed form:
  //   [0] format, [1] protocol, [2] type ('h'/'a'),
  //   ufrag: len + bytes, pwd: len + bytes,
  //   fingerprint: 32 bytes,
  //   candidates: count, then per candidate flags(protocol, type, raddr?),
  //   foundation u32, priority u32, port u16, address (kind + bytes),
  //   and for the srflx kind the same address + port again,
  //   then maybe the mailbox: tag 'm' + len + secret.
  static Uint8List _pack(String sdp, String type, Uint8List? mailbox) {
    final lines = sdp.split(RegExp(r'\r?\n'));
    String field(String prefix) {
      final line = lines.firstWhere((line) => line.startsWith(prefix),
          orElse: () => throw const FormatException('no field'));
      return line.substring(prefix.length);
    }

    final out = BytesBuilder();
    out.addByte(_format);
    out.addByte(OnlineMessage.protocol);
    out.addByte(type.codeUnitAt(0));
    void putString(String value) {
      final bytes = utf8.encode(value);
      out.addByte(bytes.length);
      out.add(bytes);
    }

    putString(field('a=ice-ufrag:'));
    putString(field('a=ice-pwd:'));
    final fingerprint = field('a=fingerprint:sha-256 ')
        .split(':')
        .map((byte) => int.parse(byte, radix: 16));
    out.add(Uint8List.fromList(fingerprint.toList()));

    // A data channel travels over UDP; the TCP candidates browsers also
    // gather only bulk the code up, so they don't go in.
    final candidates = lines
        .where((line) => line.startsWith('a=candidate:'))
        .where((line) => line.split(' ')[2] == 'udp')
        .toList();
    out.addByte(candidates.length);
    for (final candidate in candidates) {
      _packCandidate(out, candidate.substring('a=candidate:'.length));
    }
    if (mailbox != null) {
      out.addByte(_mailboxTag);
      out.addByte(mailbox.length);
      out.add(mailbox);
    }
    return Uint8List.fromList(out.toBytes());
  }

  static void _packCandidate(BytesBuilder out, String line) {
    // foundation component protocol priority address port typ type …
    final tokens = line.split(' ');
    if (tokens.length < 8) {
      throw const FormatException('short candidate');
    }
    final type = tokens[7];
    const types = {'host': 0, 'srflx': 1, 'prflx': 2, 'relay': 3};
    final typeCode = types[type];
    if (typeCode == null) {
      throw const FormatException('unknown candidate type');
    }
    // A srflx candidate names where it came from: raddr + rport.
    var raddr = '';
    var rport = 0;
    for (var i = 8; i + 1 < tokens.length; i += 2) {
      if (tokens[i] == 'raddr') raddr = tokens[i + 1];
      if (tokens[i] == 'rport') rport = int.parse(tokens[i + 1]);
    }
    final hasRelaySource = raddr.isNotEmpty;

    out.addByte(typeCode | (hasRelaySource ? 0x80 : 0));
    void put32(int value) =>
        out.add(Uint8List(4)..buffer.asByteData().setUint32(0, value));
    put32(int.parse(tokens[0])); // foundation
    put32(int.parse(tokens[3])); // priority
    void put16(int value) =>
        out.add(Uint8List(2)..buffer.asByteData().setUint16(0, value));
    put16(int.parse(tokens[5])); // port
    _putAddress(out, tokens[4]);
    if (hasRelaySource) {
      _putAddress(out, raddr);
      put16(rport);
    }
  }

  /// IPv4 as 4 bytes, IPv6 as 16, an mDNS name as text: Chrome hides the
  /// address behind one, and the far side needs the name as it is.
  static void _putAddress(BytesBuilder out, String address) {
    try {
      final v4 = Uri.parseIPv4Address(address);
      out.addByte(0);
      out.add(v4);
      return;
    } on FormatException {
      // Not IPv4; a name or IPv6.
    }
    if (address.contains(':')) {
      try {
        final v6 = Uri.parseIPv6Address(address);
        out.addByte(1);
        out.add(v6);
        return;
      } on FormatException {
        // Not IPv6 either; a name then.
      }
    }
    final bytes = utf8.encode(address);
    out.addByte(2);
    out.addByte(bytes.length);
    out.add(bytes);
  }

  static ({String sdp, Uint8List? mailbox}) _unpack(
      Uint8List bytes, String expectedType) {
    final data = ByteData.sublistView(bytes);
    // Past the format and the protocol.
    var at = 2;
    final type = String.fromCharCode(bytes[at++]);
    if (type != expectedType) {
      throw const FormatException('A code of the other side');
    }
    String takeString() {
      final length = bytes[at++];
      final value = utf8.decode(bytes.sublist(at, at + length));
      at += length;
      return value;
    }

    final ufrag = takeString();
    final pwd = takeString();
    final fingerprint = bytes
        .sublist(at, at + 32)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');
    at += 32;

    final candidateCount = bytes[at++];
    final candidates = <String>[];
    for (var i = 0; i < candidateCount; i++) {
      final flags = bytes[at++];
      const types = ['host', 'srflx', 'prflx', 'relay'];
      final type = types[flags & 0x7F];
      int take32() {
        final value = data.getUint32(at);
        at += 4;
        return value;
      }

      final foundation = take32();
      final priority = take32();
      int take16() {
        final value = data.getUint16(at);
        at += 2;
        return value;
      }

      final port = take16();
      final (address, afterAddress) = _takeAddress(bytes, at);
      at = afterAddress;
      var relaySource = '';
      if (flags & 0x80 != 0) {
        final (raddr, afterRaddr) = _takeAddress(bytes, at);
        at = afterRaddr;
        relaySource = ' raddr $raddr rport ${take16()}';
      }
      candidates.add('a=candidate:$foundation 1 udp $priority $address '
          '$port typ $type$relaySource generation 0');
    }

    Uint8List? mailbox;
    if (at + 1 < bytes.length && bytes[at] == _mailboxTag) {
      final end = at + 2 + bytes[at + 1];
      // A cut-off secret is none: the answer goes by hand.
      if (end <= bytes.length) {
        mailbox = bytes.sublist(at + 2, end);
      }
    }

    // The offer offers to be either end (actpass), the answer is active.
    final setup = expectedType == hostType ? 'actpass' : 'active';
    final sdp = 'v=0\r\n'
        'o=- 0 0 IN IP4 0.0.0.0\r\n'
        's=-\r\n'
        't=0 0\r\n'
        'a=group:BUNDLE 0\r\n'
        'a=msid-semantic:WMS\r\n'
        'm=application 9 UDP/DTLS/SCTP webrtc-datachannel\r\n'
        'c=IN IP4 0.0.0.0\r\n'
        'a=mid:0\r\n'
        'a=ice-ufrag:$ufrag\r\n'
        'a=ice-pwd:$pwd\r\n'
        'a=fingerprint:sha-256 $fingerprint\r\n'
        'a=setup:$setup\r\n'
        'a=sctp-port:5000\r\n'
        'a=max-message-size:262144\r\n'
        '${candidates.join('\r\n')}'
        '${candidates.isEmpty ? '' : '\r\n'}';
    return (sdp: sdp, mailbox: mailbox);
  }

  /// Reads an address at [at]; the record's second half is the next offset.
  static (String, int) _takeAddress(Uint8List bytes, int at) {
    final kind = bytes[at];
    if (kind == 0) {
      return (bytes.sublist(at + 1, at + 5).join('.'), at + 5);
    }
    if (kind == 1) {
      final raw = bytes.sublist(at + 1, at + 17);
      final parts = <String>[];
      for (var i = 0; i < 16; i += 2) {
        parts.add((raw[i] << 8 | raw[i + 1]).toRadixString(16));
      }
      return (parts.join(':'), at + 17);
    }
    final length = bytes[at + 1];
    return (
      utf8.decode(bytes.sublist(at + 2, at + 2 + length)),
      at + 2 + length
    );
  }
}
