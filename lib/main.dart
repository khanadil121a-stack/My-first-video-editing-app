import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

void main() => runApp(const EditorApp());

class EditorApp extends StatelessWidget {
  const EditorApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'My Video Editor',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: const EditorPage(),
      );
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});
  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  VideoPlayerController? _c;

  Future<void> _pick() async {
    final f = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (f == null) return;
    await _c?.dispose();
    final c = VideoPlayerController.file(File(f.path));
    await c.initialize();
    c.addListener(() {
      if (mounted) setState(() {});
    });
    setState(() => _c = c);
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      appBar: AppBar(title: const Text('My Video Editor')),
      body: SafeArea(
        child: c == null
            ? Center(
                child: FilledButton.icon(
                  onPressed: _pick,
                  icon: const Icon(Icons.video_library),
                  label: const Text('Video chuno'),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: c.value.aspectRatio,
                        child: VideoPlayer(c),
                      ),
                    ),
                  ),
                  Slider(
                    value: c.value.position.inMilliseconds
                        .clamp(0, c.value.duration.inMilliseconds)
                        .toDouble(),
                    max: c.value.duration.inMilliseconds
                        .clamp(1, 1 << 31)
                        .toDouble(),
                    onChanged: (v) =>
                        c.seekTo(Duration(milliseconds: v.toInt())),
                  ),
                  Text(
                      '${_fmt(c.value.position)} / ${_fmt(c.value.duration)}'),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton.filled(
                          iconSize: 36,
                          onPressed: () => c.value.isPlaying
                              ? c.pause()
                              : c.play(),
                          icon: Icon(c.value.isPlaying
                              ? Icons.pause
                              : Icons.play_arrow),
                        ),
                        OutlinedButton(
                          onPressed: _pick,
                          child: const Text('Dusra video'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
