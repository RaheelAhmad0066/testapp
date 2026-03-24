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
      await _client.from(AppConstants.streamRequestsTable).insert({
        'owner_id': ownerId,
        'target_user_id': targetUserId,
        'channel_name': channelName,
        'camera_type': cameraType,
        'audio_enabled': audioEnabled,
        'status': 'pending',
      });
      return channelName;
    } catch (e) {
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
    return _client
        .from(AppConstants.streamRequestsTable)
        .stream(primaryKey: ['id'])
        .eq('target_user_id', userId)
        .order('created_at', ascending: false)
        .map((rows) {
          // Return the latest pending/accepted request
          final active = rows.where((r) =>
              r['status'] == 'pending' || r['status'] == 'accepted').toList();
          return active.isNotEmpty ? active.first : null;
        });
  }

  /// Watch a specific request (owner watches for acceptance)
  Stream<Map<String, dynamic>?> watchRequest(String requestId) {
    return _client
        .from(AppConstants.streamRequestsTable)
        .stream(primaryKey: ['id'])
        .eq('id', requestId)
        .map((rows) => rows.isNotEmpty ? rows.first : null);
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

  /// Fetch Agora RTC token from deployed Supabase Edge Function
  Future<AgoraTokenResult?> fetchToken({
    required String channelName,
    required int uid,
    required bool isPublisher,
    int expireSeconds = 3600,
  }) async {
    try {
      final res = await _client.functions.invoke(
        'agora-token',
        headers: {'Authorization': 'Bearer ${_client.auth.currentSession?.accessToken ?? ''}'},
        body: {
          'channelName': channelName,
          'uid': uid,
          'role': isPublisher ? 'publisher' : 'subscriber',
          'expireSeconds': expireSeconds,
        },
      );
      // ignore: avoid_print
      print('[fetchToken] status: ${res.status} | data: ${res.data}');
      final data = res.data as Map<String, dynamic>;
      if (data['error'] != null) {
        // ignore: avoid_print
        print('[fetchToken] function error: ${data['error']}');
        return null;
      }
      return AgoraTokenResult(
        token: data['token'] as String,
        channelName: data['channelName'] as String,
        uid: (data['uid'] as num).toInt(),
      );
    } catch (e, st) {
      // ignore: avoid_print
      print('[fetchToken] EXCEPTION: $e\n$st');
      return null;
    }
  }
}
