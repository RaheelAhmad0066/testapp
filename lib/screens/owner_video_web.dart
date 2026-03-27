import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import '../blocs/agora/agora_bloc.dart';

Widget buildRemoteVideoView(StreamSession session) {
  if (session.remoteUid == null) return buildWaitingView(session.channelName);
  return RepaintBoundary(
    child: AgoraVideoView(
      key: ValueKey('web_video_${session.channelName}_${session.remoteUid}'),
      controller: VideoViewController.remote(
        rtcEngine: session.engine,
        canvas: VideoCanvas(uid: session.remoteUid),
        connection: RtcConnection(channelId: session.channelName),
      ),
    ),
  );
}

Widget buildWaitingView(String channelName) {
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
