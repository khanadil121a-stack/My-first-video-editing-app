import 'package:flutter/material.dart';
import 'camera.dart';
import 'effects.dart';
import 'motions.dart';

const List<double> sceneLengths = [5.0, 10.0, 20.0, 30.0];

enum AddItem { background, character, text, bubble }

enum EditItem { flip, copy, front, back, editText }

class SizeRow extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final bool enabled;
  final ValueChanged<double> onChanged;

  const SizeRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          Expanded(
            child: Slider(
              value: value.clamp(min, max).toDouble(),
              min: min,
              max: max,
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ],
      ),
    );
  }
}

class PlayRow extends StatelessWidget {
  final bool playing;
  final double time;
  final double duration;
  final String info;
  final VoidCallback onToggle;
  final ValueChanged<double> onLength;

  const PlayRow({
    super.key,
    required this.playing,
    required this.time,
    required this.duration,
    required this.info,
    required this.onToggle,
    required this.onLength,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          IconButton.filled(
            onPressed: onToggle,
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
          ),
          const SizedBox(width: 12),
          Text(
              '${time.toStringAsFixed(1)}s / ${duration.toStringAsFixed(0)}s$info'),
          const Spacer(),
          PopupMenuButton<double>(
            icon: const Icon(Icons.timer),
            tooltip: 'Scene length',
            onSelected: onLength,
            itemBuilder: (_) => [
              for (final d in sceneLengths)
                PopupMenuItem<double>(
                  value: d,
                  child: Text('${d.toStringAsFixed(0)} seconds'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ToolRow extends StatelessWidget {
  final bool hasLayer;
  final bool hasText;
  final bool canRemoveKey;
  final Set<String> effects;
  final ValueChanged<AddItem> onAdd;
  final ValueChanged<EditItem> onEdit;
  final VoidCallback onAddKey;
  final VoidCallback onRemoveKey;
  final VoidCallback onDelete;
  final ValueChanged<String> onMotion;
  final ValueChanged<String> onCamera;
  final ValueChanged<String> onEffect;

  const ToolRow({
    super.key,
    required this.hasLayer,
    required this.hasText,
    required this.canRemoveKey,
    required this.effects,
    required this.onAdd,
    required this.onEdit,
    required this.onAddKey,
    required this.onRemoveKey,
    required this.onDelete,
    required this.onMotion,
    required this.onCamera,
    required this.onEffect,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          PopupMenuButton<AddItem>(
            tooltip: 'Add',
            onSelected: onAdd,
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: AddItem.background, child: Text('Background image')),
              PopupMenuItem(
                  value: AddItem.character, child: Text('Character (PNG)')),
              PopupMenuItem(value: AddItem.text, child: Text('Text')),
              PopupMenuItem(
                  value: AddItem.bubble, child: Text('Speech bubble')),
            ],
            child: const Chip(
              avatar: Icon(Icons.add, size: 18),
              label: Text('Add'),
            ),
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.add_circle_outline, size: 18),
            label: const Text('Add key'),
            onPressed: hasLayer ? onAddKey : null,
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.remove_circle_outline, size: 18),
            label: const Text('Remove key'),
            onPressed: canRemoveKey ? onRemoveKey : null,
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            enabled: hasLayer,
            tooltip: 'Motion',
            onSelected: onMotion,
            itemBuilder: (_) => [
              for (final m in motionNames)
                PopupMenuItem<String>(value: m, child: Text(m)),
            ],
            child: const Chip(
              avatar: Icon(Icons.animation, size: 18),
              label: Text('Motion'),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'Camera',
            onSelected: onCamera,
            itemBuilder: (_) => [
              for (final m in cameraMoves)
                PopupMenuItem<String>(value: m, child: Text(m)),
            ],
            child: const Chip(
              avatar: Icon(Icons.videocam, size: 18),
              label: Text('Camera'),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'Effects',
            onSelected: onEffect,
            itemBuilder: (_) => [
              for (final n in effectNames)
                CheckedPopupMenuItem<String>(
                  value: n,
                  checked: effects.contains(n),
                  child: Text(n),
                ),
            ],
            child: const Chip(
              avatar: Icon(Icons.auto_awesome, size: 18),
              label: Text('Effects'),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<EditItem>(
            enabled: hasLayer,
            tooltip: 'Edit',
            onSelected: onEdit,
            itemBuilder: (_) => [
              const PopupMenuItem(value: EditItem.flip, child: Text('Flip')),
              const PopupMenuItem(value: EditItem.copy, child: Text('Copy')),
              const PopupMenuItem(
                  value: EditItem.front, child: Text('Bring forward')),
              const PopupMenuItem(
                  value: EditItem.back, child: Text('Send back')),
              PopupMenuItem(
                value: EditItem.editText,
                enabled: hasText,
                child: const Text('Edit text'),
              ),
            ],
            child: const Chip(
              avatar: Icon(Icons.edit, size: 18),
              label: Text('Edit'),
            ),
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.delete, size: 18),
            label: const Text('Delete'),
            onPressed: hasLayer ? onDelete : null,
          ),
        ],
      ),
    );
  }
}
