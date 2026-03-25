import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

/// Web stub for AgoraVideoView — shows a placeholder
class WebVideoPlaceholder extends StatelessWidget {
  final String? label;
  const WebVideoPlaceholder({super.key, this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off_rounded,
                color: Colors.white38, size: 40),
            const SizedBox(height: 8),
            Text(
              label ?? 'Live stream\n(mobile only)',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Web stub for waiting view
class WebWaitingView extends StatelessWidget {
  const WebWaitingView({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 10),
            Text('Connecting...',
                style: TextStyle(color: Colors.white54, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
