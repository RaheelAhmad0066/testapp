import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../blocs/agora/agora_bloc.dart';
import '../blocs/auth/auth_bloc.dart';
import '../blocs/owner_stream/owner_stream_bloc.dart';
import '../core/di/injection.dart';
import '../core/theme/app_theme.dart';
import '../data/repositories/recording_repository.dart';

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
        // Switch to Watch tab when first stream accepted
        _tabController.animateTo(1);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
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
              Tab(
                  icon: Icon(Icons.tune_rounded, size: 20),
                  text: 'Controllers'),
              Tab(
                  icon: Icon(Icons.videocam_rounded, size: 20),
                  text: 'Watch'),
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

// ── Controllers Tab — single card + status list ───────────────────────────────
class _ControllersTab extends StatelessWidget {
  final String ownerId;
  const _ControllersTab({required this.ownerId});

  @override
  Widget build(BuildContext context) {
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
            final anyActive = ownerState.anyActive;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Single Control Card ──────────────────────────────
                  _BroadcastControlCard(
                    ownerId: ownerId,
                    userIds: userIds,
                    ownerState: ownerState,
                    anyActive: anyActive,
                  ),
                  const SizedBox(height: 20),
                  // ── Per-user status list ─────────────────────────────
                  const Text('User Status',
                      style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  ...users.map((data) {
                    final userId = data['id'] as String;
                    final entry = ownerState.entryFor(userId);
                    return _UserStatusRow(
                      data: data,
                      entry: entry,
                      ownerState: ownerState,
                    );
                  }),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── Single broadcast control card ────────────────────────────────────────────
class _BroadcastControlCard extends StatelessWidget {
  final String ownerId;
  final List<String> userIds;
  final OwnerStreamState ownerState;
  final bool anyActive;

  const _BroadcastControlCard({
    required this.ownerId,
    required this.userIds,
    required this.ownerState,
    required this.anyActive,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      gradient: kGradient, shape: BoxShape.circle),
                  child: const Icon(Icons.broadcast_on_personal_rounded,
                      color: Colors.white, size: 20),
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
                              color: AppColors.textSecondary, fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Camera toggle
            Row(
              children: [
                const Text('Camera:',
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 13)),
                const SizedBox(width: 10),
                _ToggleChip(
                  label: 'Back',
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
                const SizedBox(width: 8),
                _ToggleChip(
                  label: 'Front',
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
                const Spacer(),
                // Audio toggle
                GestureDetector(
                  onTap: () {
                    context.read<OwnerStreamBloc>().add(
                        OwnerStreamAudioChanged(!ownerState.audioEnabled));
                    if (anyActive) {
                      context.read<OwnerStreamBloc>().updateAllControls();
                    }
                  },
                  child: _AudioChip(enabled: ownerState.audioEnabled),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Request / End All button
            SizedBox(
              width: double.infinity,
              child: anyActive
                  ? OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.stop_circle_rounded,
                          size: 18, color: AppColors.error),
                      label: const Text('End All Streams',
                          style: TextStyle(
                              color: AppColors.error, fontSize: 13)),
                      onPressed: () {
                        // Leave all Agora channels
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
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      icon: const Icon(Icons.send_rounded,
                          size: 18, color: Colors.white),
                      label: Text(
                        'Request Stream to All (${userIds.length})',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 13),
                      ),
                      onPressed: () =>
                          context.read<OwnerStreamBloc>().add(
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
  final OwnerStreamState ownerState;

  const _UserStatusRow({
    required this.data,
    required this.entry,
    required this.ownerState,
  });

  @override
  Widget build(BuildContext context) {
    final userId = entry.userId;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            // Avatar
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: entry.isAccepted
                    ? AppColors.success.withValues(alpha: 0.15)
                    : AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                entry.isAccepted
                    ? Icons.videocam_rounded
                    : Icons.person_rounded,
                color: entry.isAccepted
                    ? AppColors.success
                    : AppColors.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            // Email + status
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data['email'] ?? 'Unknown',
                    style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  _StatusBadge(status: entry.status),
                ],
              ),
            ),
            // Per-stream controls (flash + mic) when accepted
            if (entry.isAccepted && entry.channelName != null)
              BlocBuilder<AgoraBloc, AgoraState>(
                builder: (context, agoraState) {
                  final ms = agoraState as AgoraMultiState;
                  final session = ms.session(entry.channelName!);
                  if (session == null) return const SizedBox.shrink();
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SmallCtrlBtn(
                        icon: session.flashOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        active: session.flashOn,
                        onTap: () => context
                            .read<AgoraBloc>()
                            .add(AgoraFlashToggled(entry.channelName!)),
                      ),
                      const SizedBox(width: 6),
                      _SmallCtrlBtn(
                        icon: session.ownerMicEnabled
                            ? Icons.record_voice_over_rounded
                            : Icons.voice_over_off_rounded,
                        active: session.ownerMicEnabled,
                        onTap: () => context
                            .read<AgoraBloc>()
                            .add(AgoraOwnerMicToggled(entry.channelName!)),
                      ),
                      const SizedBox(width: 6),
                      // End individual stream
                      _SmallCtrlBtn(
                        icon: Icons.stop_circle_rounded,
                        active: true,
                        activeColor: AppColors.error,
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
            // Recordings button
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

// ── Watch Tab — grid of all active streams, tap to zoom ──────────────────────
class _WatchTab extends StatefulWidget {
  const _WatchTab();
  @override
  State<_WatchTab> createState() => _WatchTabState();
}

class _WatchTabState extends State<_WatchTab> {
  String? _zoomedChannel;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AgoraBloc, AgoraState>(
      builder: (context, agoraState) {
        final ms = agoraState as AgoraMultiState;
        final sessions =
            ms.sessions.values.where((s) => !s.isPublisher).toList();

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

        // Zoomed view
        if (_zoomedChannel != null) {
          final s = ms.session(_zoomedChannel!);
          if (s != null) {
            return Stack(
              children: [
                s.remoteUid != null
                    ? AgoraVideoView(
                        controller: VideoViewController.remote(
                          rtcEngine: s.engine,
                          canvas: VideoCanvas(uid: s.remoteUid),
                          connection:
                              RtcConnection(channelId: s.channelName),
                        ),
                      )
                    : _WaitingView(channelName: s.channelName),
                Positioned(
                  top: 14,
                  left: 14,
                  child: GestureDetector(
                    onTap: () => setState(() => _zoomedChannel = null),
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
                _StreamControls(session: s),
              ],
            );
          }
        }

        // Grid view
        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.75,
          ),
          itemCount: sessions.length,
          itemBuilder: (context, i) {
            final s = sessions[i];
            return GestureDetector(
              onTap: () => setState(() => _zoomedChannel = s.channelName),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    s.remoteUid != null
                        ? AgoraVideoView(
                            controller: VideoViewController.remote(
                              rtcEngine: s.engine,
                              canvas: VideoCanvas(uid: s.remoteUid),
                              connection: RtcConnection(
                                  channelId: s.channelName),
                            ),
                          )
                        : _WaitingView(channelName: s.channelName),
                    _LiveBadge(top: 8, left: 8),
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
              ),
            );
          },
        );
      },
    );
  }
}

// ── Stream controls overlay (zoomed view) ────────────────────────────────────
class _StreamControls extends StatelessWidget {
  final StreamSession session;
  const _StreamControls({required this.session});

  @override
  Widget build(BuildContext context) {
    final ch = session.channelName;
    return Positioned(
      bottom: 24,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _CtrlCircle(
            icon: session.flashOn
                ? Icons.flash_on_rounded
                : Icons.flash_off_rounded,
            active: session.flashOn,
            onTap: () =>
                context.read<AgoraBloc>().add(AgoraFlashToggled(ch)),
          ),
          const SizedBox(width: 14),
          _CtrlCircle(
            icon: session.ownerMicEnabled
                ? Icons.record_voice_over_rounded
                : Icons.voice_over_off_rounded,
            active: session.ownerMicEnabled,
            onTap: () =>
                context.read<AgoraBloc>().add(AgoraOwnerMicToggled(ch)),
          ),
          const SizedBox(width: 14),
          GestureDetector(
            onTap: () {
              context.read<AgoraBloc>().add(AgoraLeaveChannel(ch));
              final ownerState = context.read<OwnerStreamBloc>().state;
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
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.call_end_rounded,
                  color: Colors.white, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Helper widgets ────────────────────────────────────────────────────────────
class _CtrlCircle extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  const _CtrlCircle(
      {required this.icon, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: active
              ? AppColors.primary.withValues(alpha: 0.85)
              : Colors.black45,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}

class _SmallCtrlBtn extends StatelessWidget {
  final IconData icon;
  final bool active;
  final Color? activeColor;
  final VoidCallback onTap;
  const _SmallCtrlBtn({
    required this.icon,
    required this.active,
    required this.onTap,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        active ? (activeColor ?? AppColors.primary) : AppColors.textSecondary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Icon(icon, color: color, size: 16),
      ),
    );
  }
}

class _WaitingView extends StatelessWidget {
  final String channelName;
  const _WaitingView({required this.channelName});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Colors.white54),
            SizedBox(height: 10),
            Text('Waiting for camera...',
                style: TextStyle(color: Colors.white54, fontSize: 12)),
          ],
        ),
      ),
    );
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
  final bool selected;
  final VoidCallback onTap;
  const _ToggleChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary
              : AppColors.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected
                  ? AppColors.primary
                  : AppColors.primary.withValues(alpha: 0.3)),
        ),
        child: Text(label,
            style: TextStyle(
                color: selected ? Colors.white : AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w500)),
      ),
    );
  }
}

class _AudioChip extends StatelessWidget {
  final bool enabled;
  const _AudioChip({required this.enabled});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: enabled
            ? AppColors.primary.withValues(alpha: 0.1)
            : AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: enabled ? AppColors.primary : AppColors.error),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            enabled ? Icons.mic_rounded : Icons.mic_off_rounded,
            size: 16,
            color: enabled ? AppColors.primary : AppColors.error,
          ),
          const SizedBox(width: 4),
          Text(
            enabled ? 'Audio On' : 'Audio Off',
            style: TextStyle(
              fontSize: 12,
              color: enabled ? AppColors.primary : AppColors.error,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
