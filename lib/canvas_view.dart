import 'dart:io';
import 'package:flutter/material.dart';
import 'camera.dart';
import 'effects.dart';
import 'models.dart';

class SceneCanvas extends StatelessWidget {
  final double aspect;
  final File? bg;
  final bool bgActive;
  final double bgScale;
  final Offset bgOffset;
  final bool bgSelected;
  final List<Layer> layers;
  final Layer? selected;
  final double time;
  final double duration;
  final CamState cam;
  final Set<String> effects;
  final GlobalKey? captureKey;
  final ValueChanged<Size> onSize;
  final VoidCallback onTap;
  final ValueChanged<Layer> onLayerTap;
  final GestureScaleStartCallback onScaleStart;
  final GestureScaleUpdateCallback onScaleUpdate;

  const SceneCanvas({
    super.key,
    required this.aspect,
    required this.bg,
    required this.bgActive,
    required this.bgScale,
    required this.bgOffset,
    required this.bgSelected,
    required this.layers,
    required this.selected,
    required this.time,
    required this.duration,
    required this.cam,
    required this.effects,
    required this.onSize,
    required this.onTap,
    required this.onLayerTap,
    required this.onScaleStart,
    required this.onScaleUpdate,
    this.captureKey,
  });

  Widget _background() {
    final f = bg;
    if (f == null) {
      return Container(
        color: Colors.grey.shade900,
        alignment: Alignment.center,
        child: const Text(
          'Tap "Add" to choose a background',
          textAlign: TextAlign.center,
        ),
      );
    }
    if (!bgActive) return Container(color: Colors.grey.shade900);
    return ClipRect(
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..translate(bgOffset.dx, bgOffset.dy)
          ..scale(bgScale, bgScale, 1.0),
        child: SizedBox.expand(
          child: Image.file(f, fit: BoxFit.cover),
        ),
      ),
    );
  }

  Widget _content(Layer l) {
    return switch (l.kind) {
      LayerKind.image => l.flipped
          ? Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(-1.0, 1.0, 1.0),
              child: Image.file(l.file!, fit: BoxFit.contain),
            )
          : Image.file(l.file!, fit: BoxFit.contain),
      LayerKind.text => Text(
          l.text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
            shadows: [
              Shadow(color: Colors.black, blurRadius: 4),
              Shadow(color: Colors.black, offset: Offset(2, 2)),
            ],
          ),
        ),
      LayerKind.bubble => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.black, width: 2),
          ),
          child: Text(
            l.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.black,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
    };
  }

  Widget _layer(Layer l) {
    final isSel = identical(l, selected);
    final x = l.at(time);
    return Positioned(
      left: x.pos.dx,
      top: x.pos.dy,
      child: Transform.rotate(
        angle: x.rotation,
        child: Transform.scale(
          scale: x.scale,
          child: GestureDetector(
            onTap: () => onLayerTap(l),
            child: Container(
              width: l.width,
              decoration: BoxDecoration(
                border: Border.all(
                  color: isSel ? Colors.amber : Colors.transparent,
                  width: 2,
                ),
              ),
              child: _content(l),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: LayoutBuilder(
            builder: (context, c) {
              final size = Size(c.maxWidth, c.maxHeight);
              onSize(size);
              final dx = cam.pan.dx * size.width;
              final dy = cam.pan.dy * size.height;
              return RepaintBoundary(
                key: captureKey,
                child: ClipRect(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    onScaleStart: onScaleStart,
                    onScaleUpdate: onScaleUpdate,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..translate(dx, dy)
                              ..scale(cam.zoom, cam.zoom, 1.0),
                            child: Stack(
                              children: [
                                Positioned.fill(child: _background()),
                                ...layers
                                    .where((l) => l.visibleAt(time, duration))
                                    .map(_layer),
                              ],
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: EffectsOverlay(active: effects, time: time),
                        ),
                        if (bgSelected)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: Colors.amber, width: 3),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
