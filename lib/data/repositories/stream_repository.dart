import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';

class AgoraTokenResult {
  final String token;
  final String channelName;
  final int uid;
  const AgoraTokenResult(
      {required this.token, required this.channelName, required this.uid});
}

class StreamRepository {
  final SupabaseClient _client;
  const StreamRepository({required SupabaseClient client}) : _client = client;

  /// Owner sends a stream request to a user
  Future<String?> sendRequest({
    required String ownerId,
    required String targetUserId,
    required String cameraType,
    required bool audioEnabled,
  }) async {
    try {
      final channelName = const Uuid().v4().replaceAll('-', '').substring(0, 16);
      print('[StreamRepo] inserting request: owner=$ownerId target=$targetUserId ch=$channelName');
      await _client.from(AppConstants.streamRequestsTable).insert({
        'owner_id': ownerId,
        'target_user_id': targetUserId,
        'channel_name': channelName,
        'camera_type': cameraType,
        'audio_enabled': audioEnabled,
        'status': 'pending',
      });
      print('[StreamRepo] insert OK');
      return channelName;
    } catch (e) {
      print('[StreamRepo] ❌ insert FAILED: $e');
      return null;
    }
  }

  /// User responds to a request
  Future<void> respondToRequest(String requestId, String status) async {
    await _client
        .from(AppConstants.streamRequestsTable)
        .update({'status': status})
        .eq('id', requestId);
  }

  /// Owner ends the stream
  Future<void> endStream(String requestId) async {
    await _client
        .from(AppConstants.streamRequestsTable)
        .update({'status': 'ended'})
        .eq('id', requestId);
  }

  /// Owner updates camera/audio/flash controls mid-stream
  Future<void> updateControls({
    required String requestId,
    required String cameraType,
    required bool audioEnabled,
    bool? flashOn,
  }) async {
    final payload = <String, dynamic>{
      'camera_type': cameraType,
      'audio_enabled': audioEnabled,
    };
    if (flashOn != null) payload['flash_on'] = flashOn;
    await _client
        .from(AppConstants.streamRequestsTable)
        .update(payload)
        .eq('id', requestId);
  }

  /// Owner sends a camera switch command to a specific user
  Future<void> sendCameraSwitch({
    required String requestId,
    required String cameraType,
  }) async {
    await _client.from(AppConstants.streamRequestsTable).update({
      'camera_type': cameraType,
    }).eq('id', requestId);
  }

  /// Owner sends a flash toggle command to a specific user
  Future<void> sendFlashToggle({
    required String requestId,
    required bool flashOn,
  }) async {
    await _client.from(AppConstants.streamRequestsTable).update({
      'flash_on': flashOn,
    }).eq('id', requestId);
  }

  /// Watch incoming requests for a user (realtime)
  Stream<Map<String, dynamic>?> watchIncomingRequest(String userId) {
    final controller = StreamController<Map<String, dynamic>?>.broadcast();

    // Fetch initial active request
    Future<void> fetchLatest() async {
      final rows = await _client
          .from(AppConstants.streamRequestsTable)
          .select()
          .eq('target_user_id', userId)
          .inFilter('status', ['pending', 'accepted'])
          .order('created_at', ascending: false)
          .limit(1);
      if (!controller.isClosed) {
        controller.add(rows.isNotEmpty ? rows.first : null);
      }
    }

    fetchLatest();

    // Listen to INSERT (new request) and UPDATE (status/controls change)
    final channel = _client
        .channel('incoming_request_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: AppConstants.streamRequestsTable,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'target_user_id',
            value: userId,
          ),
          callback: (payload) {
            if (!controller.isClosed) controller.add(payload.newRecord);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: AppConstants.streamRequestsTable,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'target_user_id',
            value: userId,
          ),
          callback: (payload) {
            if (!controller.isClosed) controller.add(payload.newRecord);
          },
        )
        .subscribe();

    controller.onCancel = () {
      _client.removeChannel(channel);
      controller.close();
    };

    return controller.stream;
  }

  /// Watch a specific request (owner watches for acceptance) — true Realtime push
  Stream<Map<String, dynamic>?> watchRequest(String requestId) {
    final controller = StreamController<Map<String, dynamic>?>.broadcast();

    // Fetch initial state immediately
    _client
        .from(AppConstants.streamRequestsTable)
        .select()
        .eq('id', requestId)
        .maybeSingle()
        .then((row) {
      if (!controller.isClosed) controller.add(row);
    });

    // Subscribe to realtime UPDATE events for this row
    final channel = _client
        .channel('stream_request_$requestId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: AppConstants.streamRequestsTable,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: requestId,
          ),
          callback: (payload) {
            if (!controller.isClosed) {
              controller.add(payload.newRecord);
            }
          },
        )
        .subscribe();

    controller.onCancel = () {
      _client.removeChannel(channel);
      controller.close();
    };

    return controller.stream;
  }

  /// Get active request sent by owner to a user
  Future<Map<String, dynamic>?> getActiveRequest(
      String ownerId, String userId) async {
    final res = await _client
        .from(AppConstants.streamRequestsTable)
        .select()
        .eq('owner_id', ownerId)
        .eq('target_user_id', userId)
        .inFilter('status', ['pending', 'accepted'])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return res;
  }

  /// Generate Agora RTC token locally — no network call needed
  Future<AgoraTokenResult?> fetchToken({
    required String channelName,
    required int uid,
    required bool isPublisher,
    int expireSeconds = 3600,
  }) async {
    try {
      final token = await _buildRtcToken(
        channelName: channelName,
        uid: uid,
        isPublisher: isPublisher,
        expireSeconds: expireSeconds,
      );
      final resolvedUid = uid == 0 ? Random().nextInt(100000) + 1 : uid;
      return AgoraTokenResult(
        token: token,
        channelName: channelName,
        uid: resolvedUid,
      );
    } catch (e) {
      print('[fetchToken] EXCEPTION: $e');
      return null;
    }
  }

  // ── Local Agora Token 006 builder ──────────────────────────────────────────

  Future<String> _buildRtcToken({
    required String channelName,
    required int uid,
    required bool isPublisher,
    required int expireSeconds,
  }) async {
    const appId = AppConstants.agoraAppId;
    const appCert = AppConstants.agoraAppCertificate;
    const version = '006';

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final ts = now + 24 * 3600;
    final salt = Random().nextInt(0xffffffff) + 1;
    final uidStr = uid == 0 ? '' : '$uid';
    final expireTs = now + expireSeconds;

    // Privileges
    final Map<int, int> privileges = {1: expireTs};
    if (isPublisher) {
      privileges[2] = expireTs;
      privileges[3] = expireTs;
      privileges[4] = expireTs;
    }

    // Pack message
    final m = _packMessage(salt, ts, privileges);

    // Sign
    final toSign = Uint8List.fromList([
      ...utf8.encode(appId),
      ...utf8.encode(channelName),
      ...utf8.encode(uidStr),
      ...m,
    ]);

    final hmacKey = utf8.encode(appCert);
    final signature = Hmac(sha256, hmacKey).convert(toSign).bytes;

    // CRC32
    final crcChannel = _crc32(channelName);
    final crcUid = _crc32(uidStr);

    // Pack content
    final content = _packContent(
        Uint8List.fromList(signature), crcChannel, crcUid, m);

    final base64Str = base64.encode(content);
    return '$version$appId$base64Str';
  }

  Uint8List _packMessage(int salt, int ts, Map<int, int> privileges) {
    final buf = BytesBuilder();
    _writeUint32LE(buf, salt);
    _writeUint32LE(buf, ts);
    final keys = privileges.keys.toList()..sort();
    _writeUint16LE(buf, keys.length);
    for (final k in keys) {
      _writeUint16LE(buf, k);
      _writeUint32LE(buf, privileges[k]!);
    }
    return buf.toBytes();
  }

  Uint8List _packContent(
      Uint8List sig, int crcCh, int crcUid, Uint8List m) {
    final buf = BytesBuilder();
    _writeUint16LE(buf, sig.length);
    buf.add(sig);
    _writeUint32LE(buf, crcCh);
    _writeUint32LE(buf, crcUid);
    _writeUint16LE(buf, m.length);
    buf.add(m);
    return buf.toBytes();
  }

  void _writeUint16LE(BytesBuilder b, int v) {
    b.addByte(v & 0xff);
    b.addByte((v >> 8) & 0xff);
  }

  void _writeUint32LE(BytesBuilder b, int v) {
    b.addByte(v & 0xff);
    b.addByte((v >> 8) & 0xff);
    b.addByte((v >> 16) & 0xff);
    b.addByte((v >> 24) & 0xff);
  }

  int _crc32(String str) {
    final table = List<int>.generate(256, (i) {
      int c = i;
      for (int j = 0; j < 8; j++) {
        c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
      }
      return c;
    });
    int crc = 0xffffffff;
    for (final b in utf8.encode(str)) {
      crc = table[(crc ^ b) & 0xff] ^ (crc >> 8);
    }
    return (crc ^ 0xffffffff) & 0xffffffff;
  }
}
