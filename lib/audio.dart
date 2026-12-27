import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

class AudioClip {
  File file;
  final String name;
  double start;
  double volume;
  final AudioPlayer player = AudioPlayer();
  bool playing = false;

  AudioClip(this.file, this.name, {this.start = 0, this.volume = 1});

  Future<void> playFrom(double sceneTime) async {
    playing = true;
    try {
      await player.play(
        DeviceFileSource(file.path),
        volume: volume,
        position:
            Duration(milliseconds: ((sceneTime - start) * 1000).round()),
      );
    } catch (_) {}
  }

  Future<void> stop() async {
    playing = false;
    try {
      await player.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await player.dispose();
    } catch (_) {}
  }
}

class AudioSheet extends StatefulWidget {
  final List<AudioClip> clips;
  final double playhead;
  final Future<void> Function() onAdd;
  final VoidCallback onChanged;
  final ValueChanged<AudioClip> onRemove;

  const AudioSheet({
    super.key,
    required this.clips,
    required this.playhead,
    required this.onAdd,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<AudioSheet> createState() => _AudioSheetState();
}

class _AudioSheetState extends State<AudioSheet> {
  Widget _tile(AudioClip c) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.music_note, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(c.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  tooltip: 'Remove',
                  onPressed: () {
                    widget.onRemove(c);
                    setState(() {});
                  },
                ),
              ],
            ),
            Text('Starts at ${c.start.toStringAsFixed(1)}s'),
            const SizedBox(height: 6),
            OutlinedButton(
              onPressed: () {
                c.start = widget.playhead;
                widget.onChanged();
                setState(() {});
              },
              child: Text(
                  'Start at playhead (${widget.playhead.toStringAsFixed(1)}s)'),
            ),
            Row(
              children: [
                const Icon(Icons.volume_up, size: 20),
                Expanded(
                  child: Slider(
                    value: c.volume.clamp(0.0, 1.0).toDouble(),
                    onChanged: (v) {
                      c.volume = v;
                      widget.onChanged();
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clips = widget.clips;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Audio',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              'Move the timeline to where the sound should start, then open this sheet and tap "Start at playhead".',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            if (clips.isEmpty) const Text('No audio added yet.'),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [for (final c in clips) _tile(c)],
              ),
            ),
            const SizedBox(height: 6),
            FilledButton.icon(
              onPressed: () async {
                await widget.onAdd();
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.library_music),
              label: const Text('Add audio file'),
            ),
          ],
        ),
      ),
    );
  }
}
