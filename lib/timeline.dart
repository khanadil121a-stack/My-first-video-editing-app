import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'camera.dart';
import 'models.dart';

class TimelineBar extends StatelessWidget {
  final double duration;
  final double time;
  final List<Layer> layers;
  final Layer? selected;
  final SceneCamera cam;
  final List<double> audioStarts;
  final ValueChanged<double> onSeek;

  const TimelineBar({
    super.key,
    required this.duration,
    required this.time,
    required this.layers,
    required this.selected,
    required this.cam,
    required this.audioStarts,
    required this.onSeek,
  });

  Widget _diamond(double x, double y, double size, Color color) {
    final s = size * 0.72;
    return Positioned(
      left: x - s / 2,
      top: y - s / 2,
      child: Transform.rotate(
        angle: math.pi / 4,
        child: Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: Colors.black, width: 1),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sel = selected;
    final anyKeys = layers.any((l) => l.keys.isNotEmpty);
    final String? hint = (sel == null && !anyKeys)
        ? 'Select a character to see its keyframes'
        : ((sel != null && sel.keys.isEmpty)
            ? 'No keyframes yet. Use "Add key" or "Motion"'
            : null);
    return SizedBox(
      height: 84,
      child: LayoutBuilder(
        builder: (context, c) {
          const pad = 14.0;
          final w = c.maxWidth - pad * 2;
          double xOf(double t) => pad + (t / duration) * w;
          void seekAt(double dx) => onSeek(
              ((dx - pad) / w).clamp(0.0, 1.0).toDouble() * duration);
          final int step = duration > 20 ? 5 : (duration > 10 ? 2 : 1);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => seekAt(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Positioned(
                  left: 6,
                  right: 6,
                  top: 28,
                  height: 24,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                Positioned(
                  left: 6,
                  right: 6,
                  top: 56,
                  height: 22,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 60,
                  child: Text(
                    'camera • audio',
                    style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant),
                  ),
                ),
                for (var s = 0; s <= duration; s += step) ...[
                  Positioned(
                    left: xOf(s.toDouble()) - 0.5,
                    top: 16,
                    child: Container(width: 1, height: 8, color: cs.outline),
                  ),
                  Positioned(
                    left: xOf(s.toDouble()) - 10,
                    top: 2,
                    width: 20,
                    child: Text(
                      '${s}s',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 9),
                    ),
                  ),
                ],
                for (final l in layers)
                  if (!identical(l, sel))
                    for (final k in l.keys)
                      _diamond(xOf(k.time), 40, 10, Colors.white38),
                if (sel != null)
                  for (final k in sel.keys)
                    _diamond(xOf(k.time), 40, 18, Colors.amber),
                for (final k in cam.keys)
                  _diamond(xOf(k.time), 67, 12, Colors.cyanAccent),
                for (final s in audioStarts)
                  _diamond(xOf(math.min(s, duration)), 67, 12,
                      Colors.lightGreenAccent),
                if (hint != null)
                  Positioned(
                    left: 10,
                    right: 10,
                    top: 33,
                    child: Center(
                      child: Text(
                        hint,
                        style: TextStyle(
                            fontSize: 11, color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                Positioned(
                  left: xOf(time) - 1,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: cs.primary),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
