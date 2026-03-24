import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Agora RTC Token Builder (AccessToken2 / 006 format)
/// Implements Agora's official token algorithm in pure Dart.
class AgoraTokenBuilder {
  static const int _kJoinChannel = 1;
  static const int _kPublishAudioStream = 2;
  static const int _kPublishVideoStream = 3;
  static const int _kPublishDataStream = 4;

  static const int rolePublisher = 1;
  static const int roleSubscriber = 2;

  /// Generate an RTC token for [channelName] and [uid].
  /// [role] — use [rolePublisher] or [roleSubscriber]
  /// [expireSeconds] — token validity in seconds from now
  static String buildTokenWithUid({
    required String appId,
    required String appCertificate,
    required String channelName,
    required int uid,
    required int role,
    int expireSeconds = 3600,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final expireTs = now + expireSeconds;
    final salt = Random.secure().nextInt(0xFFFFFFFF);

    final privileges = <int, int>{
      _kJoinChannel: expireTs,
    };
    if (role == rolePublisher) {
      privileges[_kPublishAudioStream] = expireTs;
      privileges[_kPublishVideoStream] = expireTs;
      privileges[_kPublishDataStream] = expireTs;
    }

    // Build message: salt(4) + ts(4) + privileges
    final msg = _concat([
      _packUint32(salt),
      _packUint32(now),
      _packMap(privileges),
    ]);

    // Build content: appId + channelName + uid + msg
    final uidStr = uid == 0 ? '' : uid.toString();
    final content = _concat([
      Uint8List.fromList(utf8.encode(appId)),
      _packString(channelName),
      _packString(uidStr),
      msg,
    ]);

    // HMAC-SHA256 signature
    final certBytes = utf8.encode(appCertificate);
    final hmacSig = Hmac(sha256, certBytes).convert(content);
    final sigHex = hmacSig.toString(); // hex string

    // Build token content: appId + ts + salt + sigHex + privileges
    final tokenContent = _concat([
      Uint8List.fromList(utf8.encode(appId)),
      _packUint32(now),
      _packUint32(salt),
      _packString(sigHex),
      _packMap(privileges),
    ]);

    final base64Token = base64.encode(tokenContent);
    return '006$base64Token';
  }

  // ── Pack helpers ────────────────────────────────────────────────────────────

  static Uint8List _packUint32(int v) {
    final b = ByteData(4);
    b.setUint32(0, v, Endian.little);
    return b.buffer.asUint8List();
  }

  static Uint8List _packUint16(int v) {
    final b = ByteData(2);
    b.setUint16(0, v, Endian.little);
    return b.buffer.asUint8List();
  }

  static Uint8List _packString(String s) {
    final enc = Uint8List.fromList(utf8.encode(s));
    return _concat([_packUint16(enc.length), enc]);
  }

  static Uint8List _packMap(Map<int, int> m) {
    final sorted = m.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final parts = <Uint8List>[_packUint16(sorted.length)];
    for (final e in sorted) {
      parts.add(_packUint16(e.key));
      parts.add(_packUint32(e.value));
    }
    return _concat(parts);
  }

  static Uint8List _concat(List<List<int>> arrays) {
    final total = arrays.fold(0, (s, a) => s + a.length);
    final result = Uint8List(total);
    var offset = 0;
    for (final a in arrays) {
      result.setRange(offset, offset + a.length, a);
      offset += a.length;
    }
    return result;
  }
}
