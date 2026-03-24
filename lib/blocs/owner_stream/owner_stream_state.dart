part of 'owner_stream_bloc.dart';

class UserStreamEntry extends Equatable {
  final String userId;
  final String status; // '' | 'pending' | 'accepted' | 'ended'
  final String? requestId;
  final String? channelName;

  const UserStreamEntry({
    required this.userId,
    this.status = '',
    this.requestId,
    this.channelName,
  });

  bool get isActive => requestId != null;
  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';

  UserStreamEntry copyWith({
    String? status,
    String? requestId,
    String? channelName,
    bool clearRequestId = false,
    bool clearChannelName = false,
  }) {
    return UserStreamEntry(
      userId: userId,
      status: status ?? this.status,
      requestId: clearRequestId ? null : (requestId ?? this.requestId),
      channelName:
          clearChannelName ? null : (channelName ?? this.channelName),
    );
  }

  @override
  List<Object?> get props => [userId, status, requestId, channelName];
}

class OwnerStreamState extends Equatable {
  final Map<String, UserStreamEntry> entries; // userId → entry
  // Global controls — single card controls all users
  final String cameraType; // 'back' | 'front'
  final bool audioEnabled;

  const OwnerStreamState({
    this.entries = const {},
    this.cameraType = 'back',
    this.audioEnabled = true,
  });

  OwnerStreamState withEntry(UserStreamEntry entry) {
    return OwnerStreamState(
      entries: {...entries, entry.userId: entry},
      cameraType: cameraType,
      audioEnabled: audioEnabled,
    );
  }

  OwnerStreamState copyWith({
    Map<String, UserStreamEntry>? entries,
    String? cameraType,
    bool? audioEnabled,
  }) {
    return OwnerStreamState(
      entries: entries ?? this.entries,
      cameraType: cameraType ?? this.cameraType,
      audioEnabled: audioEnabled ?? this.audioEnabled,
    );
  }

  UserStreamEntry entryFor(String userId) =>
      entries[userId] ?? UserStreamEntry(userId: userId);

  bool get anyActive => entries.values.any((e) => e.isActive);

  @override
  List<Object?> get props => [entries, cameraType, audioEnabled];
}
