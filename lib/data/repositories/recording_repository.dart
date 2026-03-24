import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';

class RecordingRepository {
  final SupabaseClient _client;
  final _uuid = const Uuid();

  RecordingRepository({required SupabaseClient client}) : _client = client;

  /// Upload video and save metadata. Returns public URL or throws [StorageFailure].
  Future<String> uploadRecording(String userId, String filePath) async {
    try {
      final recordingId = _uuid.v4();
      final storagePath = '$userId/$recordingId.mp4';

      await _client.storage
          .from(AppConstants.recordingsBucket)
          .upload(storagePath, File(filePath));

      final url = _client.storage
          .from(AppConstants.recordingsBucket)
          .getPublicUrl(storagePath);

      await _client.from(AppConstants.recordingsTable).insert({
        'id': recordingId,
        'user_id': userId,
        'url': url,
        'type': 'video',
        'recorded_at': DateTime.now().toIso8601String(),
      });

      return url;
    } on StorageException catch (e) {
      throw StorageFailure('Upload failed: ${e.message}');
    } on PostgrestException catch (e) {
      throw StorageFailure('DB error: ${e.message}');
    } catch (e) {
      throw StorageFailure(e.toString());
    }
  }

  /// Stream of recordings for a user (realtime)
  Stream<List<Map<String, dynamic>>> watchRecordings(String userId) {
    return _client
        .from(AppConstants.recordingsTable)
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('recorded_at', ascending: false);
  }

  /// Stream of all users with role=user (realtime)
  Stream<List<Map<String, dynamic>>> watchUsers() {
    return _client
        .from(AppConstants.profilesTable)
        .stream(primaryKey: ['id'])
        .eq('role', AppConstants.roleUser);
  }

  Future<void> setRecordingStatus(String userId, bool isRecording) async {
    await _client.from(AppConstants.profilesTable).update({
      'is_recording': isRecording,
      'last_seen': DateTime.now().toIso8601String(),
    }).eq('id', userId);
  }
}
