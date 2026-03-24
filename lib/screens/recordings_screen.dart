import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import '../core/di/injection.dart';
import '../data/repositories/recording_repository.dart';

class RecordingsScreen extends StatelessWidget {
  final String userId;
  const RecordingsScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    final repo = sl<RecordingRepository>();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/owner'),
        ),
        title: const Text('User Recordings'),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: repo.watchRecordings(userId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.white));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text('No recordings yet', style: TextStyle(color: Colors.grey)),
            );
          }

          final docs = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final data = docs[i];
              final url = data['url'] as String? ?? '';
              final date = (data['recorded_at'] as String?)?.substring(0, 16) ?? '';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey[900],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.deepPurple,
                    child: Icon(Icons.play_arrow, color: Colors.white),
                  ),
                  title: Text(
                    'Recording $date',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  subtitle: const Text('Tap to play',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                  onTap: () => _playVideo(context, url),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _playVideo(BuildContext context, String url) {
    if (url.isEmpty) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.black,
      isScrollControlled: true,
      builder: (_) => _VideoPlayerSheet(url: url),
    );
  }
}

class _VideoPlayerSheet extends StatefulWidget {
  final String url;
  const _VideoPlayerSheet({required this.url});

  @override
  State<_VideoPlayerSheet> createState() => _VideoPlayerSheetState();
}

class _VideoPlayerSheetState extends State<_VideoPlayerSheet> {
  late VideoPlayerController _ctrl;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        setState(() => _initialized = true);
        _ctrl.play();
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[700],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _initialized
                ? AspectRatio(
                    aspectRatio: _ctrl.value.aspectRatio,
                    child: VideoPlayer(_ctrl),
                  )
                : const Center(
                    child: CircularProgressIndicator(color: Colors.white)),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: Icon(
                  _ctrl.value.isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                  size: 36,
                ),
                onPressed: () => setState(() {
                  _ctrl.value.isPlaying ? _ctrl.pause() : _ctrl.play();
                }),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
