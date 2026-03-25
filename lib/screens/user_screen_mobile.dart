import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import '../blocs/agora/agora_bloc.dart';
import '../core/theme/app_theme.dart';

Widget buildMobileVideoCard(BuildContext context, StreamSession session) {
  return Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 220,
              child: AgoraVideoView(
                controller: VideoViewController(
                  rtcEngine: session.engine,
                  canvas: const VideoCanvas(uid: 0),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  session.isFrontCamera
                      ? Icons.camera_front_rounded
                      : Icons.camera_rear_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  session.isFrontCamera ? 'Front Camera' : 'Back Camera',
                  style:
                      const TextStyle(color: AppColors.primary, fontSize: 12),
                ),
                const SizedBox(width: 16),
                Icon(
                  session.audioEnabled
                      ? Icons.mic_rounded
                      : Icons.mic_off_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  session.audioEnabled ? 'Audio On' : 'Audio Off',
                  style:
                      const TextStyle(color: AppColors.primary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Owner controls your camera',
            style:
                TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}
