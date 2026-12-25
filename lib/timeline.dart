import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'models.dart';

class TimelineBar extends StatelessWidget {
  final double duration;
  final double time;
  final Layer? selected;
  final ValueChanged<double> onSeek;

  const TimelineBar({
    super.key,
    required this.duration,
    required this.time,
    required this.selected,
    required this.onSeek,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sel = selected;
    return SizedBox(
      height: 44,
      child: LayoutBuilder(
        builder: (context, c) {
          const pad = 10.0;
          final w = c.maxWidth - pad * 2;
          double xOf(double t) => pad + (t / duration) * w;
          void seekAt(double dx) =>
              onSeek(((dx - pad) / w).clamp(0.0, 1.0) * duration);
          final step = duration > 10 ? 5 : 1;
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
                for (var s = 0; s <= duration; s += step)
                  Positioned(
                    left: xOf(s.toDouble()) - 0.5,
                    top: 0,
                    child: Container(width: 1, height: 8, color: cs.outline),
                  ),
                if (sel == null)
                  Center(
                    child: Text(
                      'Select a character to see its keyframes',
                      style: TextStyle(
                          fontSize: 11, color: cs.onSurfaceVariant),
                    ),
                  ),
                if (sel != null)
                  for (final k in sel.keys)
                    Positioned(
                      left: xOf(k.time) - 6,
                      top: 16,
                      child: Transform.rotate(
                        angle: math.pi / 4,
                        child: Container(
                            width: 12, height: 12, color: Colors.amber),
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
