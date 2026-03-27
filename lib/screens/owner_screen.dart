import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../blocs/agora/agora_bloc.dart';
import '../blocs/auth/auth_bloc.dart';
import '../blocs/owner_stream/owner_stream_bloc.dart';
import '../core/di/injection.dart';
import '../core/theme/app_theme.dart';
import '../data/repositories/recording_repository.dart';

import 'owner_video_mobile.dart'
    if (dart.library.html) 'owner_video_web.dart';

class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key});
  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends State<OwnerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String get _ownerId {
    final s = context.read<AuthBloc>().state;
    return s is AuthAuthenticated ? s.uid : '';
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<OwnerStreamBloc, OwnerStreamState>(
      listenWhen: (prev, curr) {
        for (final entry in curr.entries.values) {
          final prev_ = prev.entries[entry.userId];
          if (entry.isAccepted && prev_?.isAccepted != true) return true;
        }
        return false;
      },
      listener: (context, state) {
        for (final entry in state.entries.values) {
          final ch = entry.channelName;
          if (entry.isAccepted && ch != null) {
            final ms = context.read<AgoraBloc>().state as AgoraMultiState;
            if (ms.session(ch) == null && !ms.isLoading(ch)) {
              context.read<AgoraBloc>().add(AgoraJoinChannel(
                    channelName: ch,
                    isPublisher: false,
                  ));
            }
          }
        }
        _tabController.animateTo(1);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          elevation: 0,
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: kGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.security_rounded,
                    color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              const Text('Owner Dashboard',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary)),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout_rounded,
                  color: AppColors.textSecondary),
              onPressed: () {
                context.read<AgoraBloc>().add(const AgoraLeaveAll());
                context
                    .read<OwnerStreamBloc>()
                    .add(const OwnerStreamAllEnded());
                context.read<AuthBloc>().add(const AuthLogoutRequested());
                context.go('/login');
              },
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: AppColors.primary,
            indicatorWeight: 3,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            labelStyle:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            tabs: const [
              Tab(icon: Icon(Icons.tune_rounded, size: 20), text: 'Controllers'),
              Tab(icon: Icon(Icons.videocam_rounded, size: 20), text: 'Watch'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _ControllersTab(ownerId: _ownerId),
            const _WatchTab(),
          ],
        ),
      ),
    );
  }
}

// ── Controllers Tab ───────────────────────────────────────────────────────────
class _ControllersTab extends StatelessWidget {
  final String ownerId;
  const _ControllersTab({required this.ownerId});

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 768;
    final repo = sl<RecordingRepository>();
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: repo.watchUsers(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        final users = snapshot.data ?? [];
        if (users.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.people_outline,
                    color: AppColors.textSecondary.withValues(alpha: 0.4),
                    size: 56),
                const SizedBox(height: 10),
                const Text('No users found',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 14)),
              ],
            ),
          );
        }

        return BlocBuilder<OwnerStreamBloc, OwnerStreamState>(
          builder: (context, ownerState) {
            final userIds = users.map((u) => u['id'] as String).toList();
            final content = SingleChildScrollView(
              padding: EdgeInsets.all(isWide ? 24 : 16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: isWide
                      ? _WideControllersLayout(
                          ownerId: ownerId,
                          userIds: userIds,
                          users: users,
                          ownerState: ownerState,
                        )
                      : _NarrowControllersLayout(
                          ownerId: ownerId,
                          userIds: userIds,
                          users: users,
                          ownerState: ownerState,
                        ),
                ),
              ),
            );
            return content;
          },
        );
      },
    );
  }
}

class _WideControllersLayout extends StatelessWidget {
  final String ownerId;
  final List<String> userIds;
  final List<Map<String, dynamic>> users;
  final OwnerStreamState ownerState;

  const _WideControllersLayout({
    required this.ownerId,
    required this.userIds,
    required this.users,
    required this.ownerState,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 380,
          child: _BroadcastControlCard(
            ownerId: ownerId,
            userIds: userIds,
            ownerState: ownerState,
          ),
        ),
        const SizedBox(width: 28),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.people_rounded,
                      color: AppColors.primary, size: 18),
                  const SizedBox(width: 8),
                  Text('Users (${users.length})',
                      style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 12),
              ...users.map((data) {
                final userId = data['id'] as String;
                final entry = ownerState.entryFor(userId);
                return _UserStatusRow(data: data, entry: entry);
              }),
            ],
          ),
        ),
      ],
    );
  }
}

class _NarrowControllersLayout extends StatelessWidget {
  final String ownerId;
  final List<String> userIds;
  final List<Map<String, dynamic>> users;
  final OwnerStreamState ownerState;

  const _NarrowControllersLayout({
    required this.ownerId,
    required this.userIds,
    required this.users,
    required this.ownerState,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _BroadcastControlCard(
          ownerId: ownerId,
          userIds: userIds,
          ownerState: ownerState,
        ),
        const SizedBox(height: 20),
        const Text('User Status',
            style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        ...users.map((data) {
          final userId = data['id'] as String;
          final entry = ownerState.entryFor(userId);
          return _UserStatusRow(data: data, entry: entry);
        }),
      ],
    );
  }
}

// ── Broadcast control card ────────────────────────────────────────────────────
class _BroadcastControlCard extends StatelessWidget {
  final String ownerId;
  final List<String> userIds;
  final OwnerStreamState ownerState;

  const _BroadcastControlCard({
    required this.ownerId,
    required this.userIds,
    required this.ownerState,
  });

  @override
  Widget build(BuildContext context) {
    final anyActive = ownerState.anyActive;

    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      gradient: kGradient, shape: BoxShape.circle),
                  child: const Icon(Icons.broadcast_on_personal_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Broadcast Controls',
                          style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.bold)),
                      Text('Settings apply to all users',
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Camera row
            const Text('Camera',
                style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _ToggleChip(
                    label: 'Back Camera',
                    icon: Icons.camera_rear_rounded,
                    selected: ownerState.cameraType == 'back',
                    onTap: () {
                      context
                          .read<OwnerStreamBloc>()
                          .add(const OwnerStreamCameraChanged('back'));
                      if (anyActive) {
                        context.read<OwnerStreamBloc>().updateAllControls();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ToggleChip(
                    label: 'Front Camera',
                    icon: Icons.camera_front_rounded,
                    selected: ownerState.cameraType == 'front',
                    onTap: () {
                      context
                          .read<OwnerStreamBloc>()
                          .add(const OwnerStreamCameraChanged('front'));
                      if (anyActive) {
                        context.read<OwnerStreamBloc>().updateAllControls();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Audio row
            const Text('Audio',
                style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: () {
                  context.read<OwnerStreamBloc>().add(
                      OwnerStreamAudioChanged(!ownerState.audioEnabled));
                  if (anyActive) {
                    context.read<OwnerStreamBloc>().updateAllControls();
                  }
                },
                child: _AudioChip(enabled: ownerState.audioEnabled),
              ),
            ),
            const SizedBox(height: 18),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Action button
            SizedBox(
              width: double.infinity,
              child: anyActive
                  ? OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.stop_circle_rounded,
                          size: 18, color: AppColors.error),
                      label: const Text('End All Streams',
                          style: TextStyle(
                              color: AppColors.error, fontSize: 13)),
                      onPressed: () {
                        context
                            .read<AgoraBloc>()
                            .add(const AgoraLeaveAll());
                        context
                            .read<OwnerStreamBloc>()
                            .add(const OwnerStreamAllEnded());
                      },
                    )
                  : ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.send_rounded,
                          size: 18, color: Colors.white),
                      label: Text(
                        'Request Stream (${userIds.length} users)',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 13),
                      ),
                      onPressed: () => context.read<OwnerStreamBloc>().add(
                            OwnerStreamBroadcastSent(
                              ownerId: ownerId,
                              userIds: userIds,
                            ),
                          ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Per-user status row ───────────────────────────────────────────────────────
class _UserStatusRow extends StatelessWidget {
  final Map<String, dynamic> data;
  final UserStreamEntry entry;

  const _UserStatusRow({required this.data, required this.entry});

  @override
  Widget build(BuildContext context) {
    final userId = entry.userId;
    final name = data['name'] as String? ?? '';
    final email = data['email'] as String? ?? 'Unknown';
    final displayName = name.isNotEmpty ? name : email.split('@').first;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: entry.isAccepted
                    ? AppColors.success.withValues(alpha: 0.15)
                    : entry.isPending
                        ? Colors.orange.withValues(alpha: 0.12)
                        : AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: entry.isAccepted
                  ? const Icon(Icons.videocam_rounded,
                      color: AppColors.success, size: 18)
                  : Center(
                      child: Text(
                        displayName[0].toUpperCase(),
                        style: TextStyle(
                          color: entry.isPending
                              ? Colors.orange
                              : AppColors.primary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (name.isNotEmpty)
                    Text(
                      email,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 2),
                  _StatusBadge(status: entry.status),
                ],
              ),
            ),
            if (entry.isAccepted && entry.channelName != null)
              BlocBuilder<AgoraBloc, AgoraState>(
                builder: (context, agoraState) {
                  final ms = agoraState as AgoraMultiState;
                  final session = ms.session(entry.channelName!);
                  if (session == null) return const SizedBox.shrink();
                  return Wrap(
                    spacing: 5,
                    children: [
                      _SmallCtrlBtn(
                        icon: session.isFrontCamera
                            ? Icons.camera_front_rounded
                            : Icons.camera_rear_rounded,
                        active: true,
                        tooltip: session.isFrontCamera ? 'Front' : 'Back',
                        onTap: () {
                          final newCamera =
                              session.isFrontCamera ? 'back' : 'front';
                          context
                              .read<OwnerStreamBloc>()
                              .sendCameraSwitch(entry.channelName!, newCamera);
                          context
                              .read<AgoraBloc>()
                              .add(AgoraSwitchCamera(entry.channelName!));
                        },
                      ),
                      _SmallCtrlBtn(
                        icon: session.flashOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        active: session.flashOn,
                        tooltip: 'Flash',
                        onTap: () {
                          context.read<OwnerStreamBloc>().sendFlashToggle(
                              entry.channelName!, !session.flashOn);
                          context
                              .read<AgoraBloc>()
                              .add(AgoraFlashToggled(entry.channelName!));
                        },
                      ),
                      _SmallCtrlBtn(
                        icon: session.remoteUserMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        active: !session.remoteUserMuted,
                        tooltip: session.remoteUserMuted
                            ? 'Unmute User'
                            : 'Mute User',
                        onTap: () => context.read<AgoraBloc>().add(
                            AgoraRemoteUserMuteToggled(entry.channelName!)),
                      ),
                      _SmallCtrlBtn(
                        icon: session.ownerMicEnabled
                            ? Icons.record_voice_over_rounded
                            : Icons.voice_over_off_rounded,
                        active: session.ownerMicEnabled,
                        tooltip: 'Owner Mic',
                        onTap: () => context
                            .read<AgoraBloc>()
                            .add(AgoraOwnerMicToggled(entry.channelName!)),
                      ),
                      _SmallCtrlBtn(
                        icon: Icons.stop_circle_rounded,
                        active: true,
                        activeColor: AppColors.error,
                        tooltip: 'End',
                        onTap: () {
                          context
                              .read<AgoraBloc>()
                              .add(AgoraLeaveChannel(entry.channelName!));
                          context
                              .read<OwnerStreamBloc>()
                              .add(OwnerStreamEnded(userId));
                        },
                      ),
                    ],
                  );
                },
              ),
            IconButton(
              icon: const Icon(Icons.video_library_rounded,
                  color: AppColors.primary, size: 18),
              onPressed: () => context.go('/owner/recordings/$userId'),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Watch Tab ─────────────────────────────────────────────────────────────────
class _WatchTab extends StatefulWidget {
  const _WatchTab();
  @override
  State<_WatchTab> createState() => _WatchTabState();
}

class _WatchTabState extends State<_WatchTab> {
  final _zoomedChannel = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _zoomedChannel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 768;

    return BlocBuilder<AgoraBloc, AgoraState>(
      buildWhen: (prev, curr) {
        if (prev is AgoraMultiState && curr is AgoraMultiState) {
          return prev.sessions != curr.sessions ||
              prev.loading != curr.loading;
        }
        return true;
      },
      builder: (context, agoraState) {
        final ms = agoraState as AgoraMultiState;
        final sessions =
            ms.sessions.values.where((s) => !s.isPublisher).toList();

        // Reset zoom if session gone
        if (_zoomedChannel.value != null &&
            ms.session(_zoomedChannel.value!) == null) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _zoomedChannel.value = null);
        }

        if (ms.loading.values.any((v) => v) && sessions.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppColors.primary),
                SizedBox(height: 14),
                Text('Connecting...',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 14)),
              ],
            ),
          );
        }

        if (sessions.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.videocam_off_rounded,
                      color: AppColors.textSecondary, size: 36),
                ),
                const SizedBox(height: 16),
                const Text('No active streams',
                    style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                const Text('Request streams from the Controllers tab',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 13),
                    textAlign: TextAlign.center),
              ],
            ),
          );
        }

        final crossAxisCount = isWide
            ? (MediaQuery.of(context).size.width >= 1200 ? 3 : 2)
            : 2;

        // Grid + zoom overlay — video views never rebuild on zoom change
        return Stack(
          children: [
            // ── Grid (always present, never rebuilds on zoom) ──────────────
            GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.75,
              ),
              itemCount: sessions.length,
              itemBuilder: (context, i) {
                final s = sessions[i];
                return ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      buildRemoteVideoView(s),
                      _LiveBadge(top: 8, left: 8),
                      // Screen share badge
                      if (s.isScreenShare)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF6C3FC5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.screen_share_rounded,
                                    color: Colors.white, size: 10),
                                SizedBox(width: 3),
                                Text('SCREEN',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ),
                      // Tap overlay — only this rebuilds
                      Positioned.fill(
                        child: ValueListenableBuilder<String?>(
                          valueListenable: _zoomedChannel,
                          builder: (_, zoomed, __) => GestureDetector(
                            onTap: () => _zoomedChannel.value = s.channelName,
                            child: Container(color: Colors.transparent),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(Icons.zoom_out_map_rounded,
                              color: Colors.white, size: 14),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // ── Zoom overlay — only renders when zoomed ────────────────────
            ValueListenableBuilder<String?>(
              valueListenable: _zoomedChannel,
              builder: (_, zoomed, __) {
                if (zoomed == null) return const SizedBox.shrink();
                final s = ms.session(zoomed);
                if (s == null) return const SizedBox.shrink();
                return Stack(
                  children: [
                    buildRemoteVideoView(s),
                    Positioned(
                      top: 14,
                      left: 14,
                      child: GestureDetector(
                        onTap: () => _zoomedChannel.value = null,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(Icons.arrow_back_rounded,
                              color: Colors.white, size: 20),
                        ),
                      ),
                    ),
                    _LiveBadge(top: 14, right: 14),
                    _ZoomedStreamControls(session: s),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

// ── Zoomed stream controls ────────────────────────────────────────────────────
class _ZoomedStreamControls extends StatelessWidget {
  final StreamSession session;
  const _ZoomedStreamControls({required this.session});

  @override
  Widget build(BuildContext context) {
    final ch = session.channelName;
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Colors.black.withValues(alpha: 0.85),
              Colors.transparent,
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _CtrlBtn(
                  icon: session.isFrontCamera
                      ? Icons.camera_front_rounded
                      : Icons.camera_rear_rounded,
                  label: session.isFrontCamera ? 'Front' : 'Back',
                  active: true,
                  onTap: () {
                    final newCamera =
                        session.isFrontCamera ? 'back' : 'front';
                    context
                        .read<OwnerStreamBloc>()
                        .sendCameraSwitch(ch, newCamera);
                    context
                        .read<AgoraBloc>()
                        .add(AgoraSwitchCamera(ch));
                  },
                ),
                _CtrlBtn(
                  icon: session.flashOn
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  label: 'Flash',
                  active: session.flashOn,
                  onTap: () {
                    context
                        .read<OwnerStreamBloc>()
                        .sendFlashToggle(ch, !session.flashOn);
                    context
                        .read<AgoraBloc>()
                        .add(AgoraFlashToggled(ch));
                  },
                ),
                _CtrlBtn(
                  icon: session.remoteUserMuted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  label: session.remoteUserMuted ? 'Muted' : 'User Mic',
                  active: !session.remoteUserMuted,
                  onTap: () => context
                      .read<AgoraBloc>()
                      .add(AgoraRemoteUserMuteToggled(ch)),
                ),
                _CtrlBtn(
                  icon: session.ownerMicEnabled
                      ? Icons.record_voice_over_rounded
                      : Icons.voice_over_off_rounded,
                  label: 'My Mic',
                  active: session.ownerMicEnabled,
                  onTap: () => context
                      .read<AgoraBloc>()
                      .add(AgoraOwnerMicToggled(ch)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      final allOn =
                          context.read<AgoraBloc>().state as AgoraMultiState;
                      final anyMicOn =
                          allOn.sessions.values.any((s) => s.ownerMicEnabled);
                      context
                          .read<AgoraBloc>()
                          .add(AgoraOwnerMicToggledAll(!anyMicOn));
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.campaign_rounded,
                              color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text('Speak to All',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () {
                    context.read<AgoraBloc>().add(AgoraLeaveChannel(ch));
                    final ownerState =
                        context.read<OwnerStreamBloc>().state;
                    final entry = ownerState.entries.values
                        .where((e) => e.channelName == ch)
                        .firstOrNull;
                    if (entry != null) {
                      context
                          .read<OwnerStreamBloc>()
                          .add(OwnerStreamEnded(entry.userId));
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.call_end_rounded,
                            color: Colors.white, size: 18),
                        SizedBox(width: 6),
                        Text('End',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Helper widgets ────────────────────────────────────────────────────────────
class _CtrlBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _CtrlBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active
                  ? AppColors.primary.withValues(alpha: 0.85)
                  : Colors.black45,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _SmallCtrlBtn extends StatelessWidget {
  final IconData icon;
  final bool active;
  final Color? activeColor;
  final String? tooltip;
  final VoidCallback onTap;
  const _SmallCtrlBtn({
    required this.icon,
    required this.active,
    required this.onTap,
    this.activeColor,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        active ? (activeColor ?? AppColors.primary) : AppColors.textSecondary;
    final btn = GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Icon(icon, color: color, size: 15),
      ),
    );
    if (tooltip != null) return Tooltip(message: tooltip!, child: btn);
    return btn;
  }
}

class _LiveBadge extends StatelessWidget {
  final double top;
  final double? left;
  final double? right;
  const _LiveBadge({required this.top, this.left, this.right});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.fiber_manual_record, color: Colors.white, size: 8),
            SizedBox(width: 3),
            Text('LIVE',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    if (status.isEmpty) {
      return const Text('Idle',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 11));
    }
    final (color, label) = switch (status) {
      'pending' => (Colors.orange, '⏳ Pending'),
      'accepted' => (AppColors.success, '🟢 Streaming'),
      'declined' => (AppColors.error, '❌ Declined'),
      _ => (AppColors.textSecondary, status),
    };
    return Text(label,
        style: TextStyle(
            color: color, fontSize: 11, fontWeight: FontWeight.w500));
  }
}

class _ToggleChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  const _ToggleChip(
      {required this.label, required this.selected, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary
              : AppColors.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: selected
                  ? AppColors.primary
                  : AppColors.primary.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15,
                  color: selected ? Colors.white : AppColors.primary),
              const SizedBox(width: 6),
            ],
            Text(label,
                style: TextStyle(
                    color: selected ? Colors.white : AppColors.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _AudioChip extends StatelessWidget {
  final bool enabled;
  const _AudioChip({required this.enabled});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: enabled
            ? AppColors.primary.withValues(alpha: 0.08)
            : AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: enabled ? AppColors.primary : AppColors.error),
      ),
      child: Row(
        children: [
          Icon(
            enabled ? Icons.mic_rounded : Icons.mic_off_rounded,
            size: 16,
            color: enabled ? AppColors.primary : AppColors.error,
          ),
          const SizedBox(width: 8),
          Text(
            enabled ? 'Audio Enabled' : 'Audio Disabled',
            style: TextStyle(
              fontSize: 13,
              color: enabled ? AppColors.primary : AppColors.error,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Container(
            width: 36,
            height: 20,
            decoration: BoxDecoration(
              color: enabled
                  ? AppColors.primary
                  : AppColors.textSecondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(10),
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 150),
              alignment: enabled ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: const BoxDecoration(
                    color: Colors.white, shape: BoxShape.circle),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
