import 'package:flutter/material.dart';
import '../blocs/agora/agora_bloc.dart';
import '../widgets/agora_video_stub.dart';

Widget buildRemoteVideoView(StreamSession session) {
  return const WebVideoPlaceholder(label: 'Live stream\n(mobile only)');
}

Widget buildWaitingView(String channelName) {
  return const WebWaitingView();
}
