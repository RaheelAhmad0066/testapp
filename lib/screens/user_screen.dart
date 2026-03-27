import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../blocs/agora/agora_bloc.dart';
import '../blocs/auth/auth_bloc.dart';
import '../blocs/permission/permission_bloc.dart';
import '../blocs/stream_request/stream_request_bloc.dart';
import '../core/theme/app_theme.dart';
import '../services/background_service.dart';
import '../services/screen_share_service.dart';
import '../widgets/agora_video_stub.dart';

// Only import Agora on non-web
import 'user_screen_mobile.dart'
    if (dart.library.html) 'user_screen_web.dart';

class UserScreen extends StatefulWidget {
  const UserScreen({super.key});
  @override
  State<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen> {
  @override
  void initState() {
    super.initState();
    final uid = _uid();
    context.read<StreamRequestBloc>().add(StreamRequestWatchStarted(uid));
    context.read<PermissionBloc>().add(const PermissionRequested());
  }

  String _uid() {
    final s = context.read<AuthBloc>().state;
    return s is AuthAuthenticated ? s.uid : '';
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 768;

    return Scaffold(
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
              child: const Icon(Icons.person_rounded,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            const Text('User Panel',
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
            onPressed: () async {
              await stopBackgroundService();
              if (!context.mounted) return;
              context.read<AgoraBloc>().add(const AgoraLeaveAll());
              context.read<AuthBloc>().add(const AuthLogoutRequested());
              context.go('/login');
            },
          ),
        ],
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<StreamRequestBloc, StreamRequestState>(
            listenWhen: (prev, curr) =>
                curr is StreamRequestPending && prev is! StreamRequestPending,
            listener: (context, state) {
              if (state is StreamRequestPending) {
                _showRequestDialog(context, state.request);
              }
            },
          ),
          BlocListener<StreamRequestBloc, StreamRequestState>(
            listenWhen: (prev, curr) =>
                curr is StreamRequestActive && prev is! StreamRequestActive,
            listener: (context, state) {
              if (state is StreamRequestActive) {
                if (kIsWeb) return; // Agora not supported on web
                final channelName = state.channelName;
                final ms =
                    context.read<AgoraBloc>().state as AgoraMultiState;
                if (ms.session(channelName) != null ||
                    ms.isLoading(channelName)) return;
                startStreamService();
                context.read<AgoraBloc>().add(AgoraJoinChannel(
                      channelName: channelName,
                      isPublisher: true,
                      cameraType: state.cameraType,
                      audioEnabled: state.audioEnabled,
                    ));
              }
            },
          ),
          BlocListener<StreamRequestBloc, StreamRequestState>(
            listenWhen: (prev, curr) {
              if (curr is! StreamRequestActive ||
                  prev is! StreamRequestActive) return false;
              return curr.cameraType != prev.cameraType ||
                  curr.flashOn != prev.flashOn ||
                  curr.audioEnabled != prev.audioEnabled;
            },
            listener: (context, state) {
              if (kIsWeb) return;
              if (state is! StreamRequestActive) return;
              final ms =
                  context.read<AgoraBloc>().state as AgoraMultiState;
              final session = ms.session(state.channelName);
              if (session == null) return;
              final newFront = state.cameraType == 'front';
              if (session.isFrontCamera != newFront) {
                context
                    .read<AgoraBloc>()
                    .add(AgoraSwitchCamera(state.channelName));
              }
              if (session.flashOn != state.flashOn) {
                context
                    .read<AgoraBloc>()
                    .add(AgoraFlashToggled(state.channelName));
              }
              if (session.audioEnabled != state.audioEnabled) {
                context
                    .read<AgoraBloc>()
                    .add(AgoraAudioToggled(state.channelName));
              }
            },
          ),
          BlocListener<StreamRequestBloc, StreamRequestState>(
            listenWhen: (prev, curr) =>
                curr is StreamRequestIdle && prev is! StreamRequestIdle,
            listener: (context, state) {
              stopStreamService();
              if (kIsWeb) return;
              final ms =
                  context.read<AgoraBloc>().state as AgoraMultiState;
              for (final s in ms.sessions.values) {
                if (s.isPublisher) {
                  context
                      .read<AgoraBloc>()
                      .add(AgoraLeaveChannel(s.channelName));
                }
              }
            },
          ),
        ],
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isWide ? 900 : double.infinity),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isWide ? 32 : 20),
              child: isWide
                  ? _WideLayout(onShowDialog: _showRequestDialog)
                  : _NarrowLayout(onShowDialog: _showRequestDialog),
            ),
          ),
        ),
      ),
    );
  }

  void _showRequestDialog(
      BuildContext context, Map<String, dynamic> req) {
    final cameraType = req['camera_type'] as String? ?? 'back';
    final audioEnabled = req['audio_enabled'] as bool? ?? true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RequestDialog(
        cameraType: cameraType,
        audioEnabled: audioEnabled,
        onAccept: () => context
            .read<StreamRequestBloc>()
            .add(const StreamRequestAccepted()),
        onDecline: () => context
            .read<StreamRequestBloc>()
            .add(const StreamRequestDeclined()),
      ),
    );
  }
}

// ── Wide layout (desktop/tablet) ──────────────────────────────────────────────
class _WideLayout extends StatelessWidget {
  final void Function(BuildContext, Map<String, dynamic>) onShowDialog;
  const _WideLayout({required this.onShowDialog});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 3, child: _StreamSection()),
        const SizedBox(width: 24),
        Expanded(flex: 2, child: _PermissionsSection()),
      ],
    );
  }
}

// ── Narrow layout (mobile) ────────────────────────────────────────────────────
class _NarrowLayout extends StatelessWidget {
  final void Function(BuildContext, Map<String, dynamic>) onShowDialog;
  const _NarrowLayout({required this.onShowDialog});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StreamSection(),
        const SizedBox(height: 24),
        _PermissionsSection(),
      ],
    );
  }
}

// ── Stream section ────────────────────────────────────────────────────────────
class _StreamSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StreamRequestBloc, StreamRequestState>(
      builder: (context, reqState) {
        if (reqState is StreamRequestActive) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Live Stream',
                  style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              if (kIsWeb)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: const SizedBox(
                            height: 220,
                            child: WebVideoPlaceholder(
                              label: 'Live stream is active\n(video preview on mobile only)',
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _StreamInfoBar(
                          cameraType: reqState.cameraType,
                          audioEnabled: reqState.audioEnabled,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Owner controls your camera',
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 11),
                        ),
                        if (!kIsWeb) ...[
                          const SizedBox(height: 12),
                          _ScreenShareButton(
                              channelName: reqState.channelName),
                        ],
                      ],
                    ),
                  ),
                )
              else
                _MobileStreamCard(),
            ],
          );
        }

        return BlocBuilder<AgoraBloc, AgoraState>(
          builder: (context, agoraState) {
            final ms = agoraState as AgoraMultiState;
            final isLoading = ms.loading.values.any((v) => v);
            if (isLoading) {
              return Card(
                child: const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: AppColors.primary),
                        SizedBox(height: 10),
                        Text('Connecting stream...',
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          },
        );
      },
    );
  }
}

class _MobileStreamCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AgoraBloc, AgoraState>(
      builder: (context, agoraState) {
        final ms = agoraState as AgoraMultiState;
        final activeSessions =
            ms.sessions.values.where((s) => s.isPublisher).toList();
        if (activeSessions.isEmpty) return const SizedBox.shrink();
        final session = activeSessions.first;
        return buildMobileVideoCard(context, session);
      },
    );
  }
}

// ── Permissions section ───────────────────────────────────────────────────────
class _PermissionsSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Permissions',
            style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: BlocBuilder<PermissionBloc, PermissionState>(
              builder: (context, permState) {
                if (permState is PermissionLoading ||
                    permState is PermissionInitial) {
                  return const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary));
                }
                if (permState is PermissionUpdated) {
                  return Column(
                    children: [
                      ...permState.permissions.entries
                          .map((e) => _PermTile(name: e.key, granted: e.value)),
                      if (!permState.allGranted) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.security_rounded, size: 18),
                            label: const Text('Grant All Permissions'),
                            onPressed: () => context
                                .read<PermissionBloc>()
                                .add(const PermissionRequested()),
                          ),
                        ),
                      ],
                    ],
                  );
                }
                return const SizedBox();
              },
            ),
          ),
        ),
      ],
    );
  }
}

// ── Stream info bar ───────────────────────────────────────────────────────────
class _StreamInfoBar extends StatelessWidget {
  final String cameraType;
  final bool audioEnabled;
  const _StreamInfoBar(
      {required this.cameraType, required this.audioEnabled});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            cameraType == 'front'
                ? Icons.camera_front_rounded
                : Icons.camera_rear_rounded,
            size: 16,
            color: AppColors.primary,
          ),
          const SizedBox(width: 6),
          Text(
            cameraType == 'front' ? 'Front Camera' : 'Back Camera',
            style: const TextStyle(color: AppColors.primary, fontSize: 12),
          ),
          const SizedBox(width: 16),
          Icon(
            audioEnabled ? Icons.mic_rounded : Icons.mic_off_rounded,
            size: 16,
            color: AppColors.primary,
          ),
          const SizedBox(width: 6),
          Text(
            audioEnabled ? 'Audio On' : 'Audio Off',
            style: const TextStyle(color: AppColors.primary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ── Request dialog ────────────────────────────────────────────────────────────
class _RequestDialog extends StatelessWidget {
  final String cameraType;
  final bool audioEnabled;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  const _RequestDialog({
    required this.cameraType,
    required this.audioEnabled,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                    gradient: kGradient, shape: BoxShape.circle),
                child: const Icon(Icons.videocam_rounded,
                    color: Colors.white, size: 30),
              ),
              const SizedBox(height: 16),
              const Text('Stream Request',
                  style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Owner wants to access your camera',
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 13),
                  textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _InfoChip(
                    icon: Icons.camera_alt_rounded,
                    label: cameraType == 'front' ? 'Front Cam' : 'Back Cam',
                  ),
                  const SizedBox(width: 10),
                  _InfoChip(
                    icon: audioEnabled
                        ? Icons.mic_rounded
                        : Icons.mic_off_rounded,
                    label: audioEnabled ? 'Audio On' : 'Audio Off',
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        onDecline();
                      },
                      child: const Text('Decline',
                          style: TextStyle(color: AppColors.error)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        onAccept();
                      },
                      child: const Text('Accept',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Helper widgets ────────────────────────────────────────────────────────────
class _PermTile extends StatelessWidget {
  final String name;
  final bool granted;
  const _PermTile({required this.name, required this.granted});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: granted
                  ? AppColors.success.withValues(alpha: 0.1)
                  : AppColors.error.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              granted ? Icons.check_rounded : Icons.close_rounded,
              color: granted ? AppColors.success : AppColors.error,
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Text(name,
              style: const TextStyle(
                  color: AppColors.textPrimary, fontSize: 14)),
          const Spacer(),
          Text(
            granted ? 'Granted' : 'Denied',
            style: TextStyle(
              color: granted ? AppColors.success : AppColors.error,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ── Screen Share Button ───────────────────────────────────────────────────────
class _ScreenShareButton extends StatelessWidget {
  final String channelName;
  const _ScreenShareButton({required this.channelName});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AgoraBloc, AgoraState>(
      builder: (context, state) {
        final ms = state as AgoraMultiState;
        final screenCh = '${channelName}_screen';
        final isSharing = ms.sessions.containsKey(screenCh);

        return SizedBox(
          width: double.infinity,
          child: isSharing
              ? OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.stop_screen_share_rounded,
                      size: 18, color: AppColors.error),
                  label: const Text('Stop Screen Share',
                      style: TextStyle(color: AppColors.error)),
                  onPressed: () async {
                    await stopScreenShare();
                    if (!context.mounted) return;
                    context
                        .read<AgoraBloc>()
                        .add(AgoraScreenShareStopped(channelName));
                  },
                )
              : ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6C3FC5),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.screen_share_rounded,
                      size: 18, color: Colors.white),
                  label: const Text('Share Screen',
                      style: TextStyle(color: Colors.white)),
                  onPressed: () async {
                    final ok = await requestScreenShare();
                    if (!ok) return;
                    if (!context.mounted) return;
                    context
                        .read<AgoraBloc>()
                        .add(AgoraScreenShareStarted(
                          channelName,
                          resultCode: 0,
                          intentData: '',
                        ));
                  },
                ),
        );
      },
    );
  }
}
