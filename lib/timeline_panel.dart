import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'audio.dart';
import 'models.dart';
import 'scene_controller.dart';
import 'scene_ranges.dart';

class TimelinePanel extends StatelessWidget {
  final SceneController sc;
  final VoidCallback onSplit;
  const TimelinePanel({super.key, required this.sc, required this.onSplit});

  static const double _pad = 12;
  static const double _rowH = 34;
  static const double _handle = 18;

  Widget _diamond(double x, double y, double size, Color color) {
    final s = size * 0.72;
    return Positioned(
      left: x - s / 2,
      top: y - s / 2,
      child: IgnorePointer(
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
      ),
    );
  }

  Widget _row(void Function(double) seekDx, List<Widget> children) {
    return SizedBox(
      height: _rowH,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => seekDx(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => seekDx(d.localPosition.dx),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _handleBox(
      bool leftSide, void Function(double) onDrag, double pps) {
    return Positioned(
      left: leftSide ? 0 : null,
      right: leftSide ? null : 0,
      top: 0,
      bottom: 0,
      width: _handle,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => onDrag(d.delta.dx / pps),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.amber,
            borderRadius: BorderRadius.horizontal(
              left: leftSide ? const Radius.circular(8) : Radius.zero,
              right: leftSide ? Radius.zero : const Radius.circular(8),
            ),
          ),
          child: const Center(
            child: Icon(Icons.more_vert, size: 14, color: Colors.black),
          ),
        ),
      ),
    );
  }

  Widget _bar({
    required double left,
    required double width,
    required double pps,
    required Color color,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required void Function(double) onMove,
    void Function(double)? onTrimL,
    void Function(double)? onTrimR,
  }) {
    final w = math.max(width, 28.0);
    return Positioned(
      left: left,
      top: 3,
      width: w,
      height: _rowH - 6,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: onTap,
              onHorizontalDragStart: (_) => onTap(),
              onHorizontalDragUpdate: (d) => onMove(d.delta.dx / pps),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                  border:
                      selected ? Border.all(color: Colors.amber, width: 2) : null,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Colors.white),
                ),
              ),
            ),
          ),
          if (selected && onTrimL != null) _handleBox(true, onTrimL, pps),
          if (selected && onTrimR != null) _handleBox(false, onTrimR, pps),
        ],
      ),
    );
  }

  List<Widget> _motionBars(
      Layer l, double pps, double Function(double) xOf) {
    final out = <Widget>[];
    var i = 0;
    while (i < l.keys.length) {
      final tag = l.keys[i].tag;
      if (tag == null) {
        i++;
        continue;
      }
      var j = i;
      while (j + 1 < l.keys.length && l.keys[j + 1].tag == tag) {
        j++;
      }
      final a = l.keys[i].time;
      final b = l.keys[j].time;
      final wpx = math.max((b - a) * pps, 14.0);
      out.add(
        Positioned(
          left: xOf(a),
          top: _rowH - 14,
          width: wpx,
          height: 9,
          child: IgnorePointer(
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.purpleAccent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: wpx > 44
                  ? Text(
                      tag,
                      style: const TextStyle(fontSize: 7, color: Colors.black),
                    )
                  : null,
            ),
          ),
        ),
      );
      i = j + 1;
    }
    return out;
  }

  List<Widget> _rows(
    ColorScheme cs,
    double pps,
    double Function(double) xOf,
    void Function(double) seekDx,
  ) {
    final rows = <Widget>[];
    final dur = sc.duration;

    // camera
    rows.add(_row(seekDx, [
      Positioned(
        right: 8,
        top: 10,
        child: IgnorePointer(
          child: Text(
            'camera',
            style: TextStyle(fontSize: 9, color: cs.onSurfaceVariant),
          ),
        ),
      ),
      for (final k in sc.cam.keys)
        _diamond(xOf(k.time), _rowH / 2, 12, Colors.cyanAccent),
    ]));

    // background
    if (sc.bg != null) {
      final s = sc.bgStart;
      final e = sc.bgEnd ?? dur;
      rows.add(_row(seekDx, [
        _bar(
          left: xOf(s),
          width: (e - s) * pps,
          pps: pps,
          color: Colors.deepOrange.shade700,
          label: 'Background',
          selected: sc.bgSel,
          onTap: sc.selectBg,
          onMove: sc.moveBgBy,
          onTrimL: sc.trimBgStart,
          onTrimR: sc.trimBgEnd,
        ),
      ]));
    }

    // characters and text (top-most first)
    for (final l in sc.layers.reversed) {
      final s = l.start;
      final e = l.endAt(dur);
      rows.add(_row(seekDx, [
        _bar(
          left: xOf(s),
          width: (e - s) * pps,
          pps: pps,
          color: l.kind == LayerKind.image
              ? Colors.indigo.shade600
              : Colors.teal.shade700,
          label: l.kind == LayerKind.image ? 'Character' : l.text,
          selected: identical(l, sc.selected),
          onTap: () => sc.selectLayer(l),
          onMove: (dt) => sc.moveLayerBy(l, dt),
          onTrimL: (dt) => sc.trimLayerStart(l, dt),
          onTrimR: (dt) => sc.trimLayerEnd(l, dt),
        ),
        ..._motionBars(l, pps, xOf),
        for (final k in l.keys)
          if (k.tag == null) _diamond(xOf(k.time), _rowH / 2, 12, Colors.amber),
      ]));
    }

    // audio
    for (final AudioClip c in sc.audio) {
      final len = sc.audioLen[c] ?? 3.0;
      final end = math.min(c.start + len, dur);
      rows.add(_row(seekDx, [
        _bar(
          left: xOf(c.start),
          width: (end - c.start) * pps,
          pps: pps,
          color: Colors.green.shade700,
          label: c.name,
          selected: identical(c, sc.selAudio),
          onTap: () => sc.selectAudio(c),
          onMove: (dt) {
            c.start = (c.start + dt).clamp(0.0, dur - 0.2).toDouble();
            sc.audioChanged();
          },
        ),
      ]));
    }

    if (sc.bg == null && sc.layers.isEmpty && sc.audio.isEmpty) {
      rows.add(Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          'Add a background, character or audio to see its track here.',
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
        ),
      ));
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: 196,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth - _pad * 2;
          final pps = w / sc.duration;
          double xOf(double t) => _pad + t * pps;
          void seekDx(double dx) => sc.seek(
              ((dx - _pad) / pps).clamp(0.0, sc.duration).toDouble());
          final step = sc.duration > 40
              ? 10
              : (sc.duration > 20 ? 5 : (sc.duration > 10 ? 2 : 1));
          return Column(
            children: [
              SizedBox(
                height: 30,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      const Text(
                        'Timeline',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: onSplit,
                        icon: const Icon(Icons.content_cut, size: 16),
                        label:
                            const Text('Split', style: TextStyle(fontSize: 12)),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                height: 22,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => seekDx(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) => seekDx(d.localPosition.dx),
                  child: Stack(
                    children: [
                      for (var s = 0; s <= sc.duration; s += step)
                        Positioned(
                          left: xOf(s.toDouble()) - 12,
                          top: 4,
                          width: 24,
                          child: Text(
                            '${s}s',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 9),
                          ),
                        ),
                      Positioned(
                        left: xOf(sc.t) - 1,
                        top: 0,
                        bottom: 0,
                        width: 2,
                        child: Container(color: cs.primary),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    ListView(
                      padding: EdgeInsets.zero,
                      children: _rows(cs, pps, xOf, seekDx),
                    ),
                    Positioned(
                      left: xOf(sc.t) - 1,
                      top: 0,
                      bottom: 0,
                      width: 2,
                      child: IgnorePointer(child: Container(color: cs.primary)),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
