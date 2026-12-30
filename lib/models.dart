import 'dart:io';
import 'package:flutter/material.dart';

class Ratio {
  final String name;
  final String label;
  final String hint;
  final double value;
  final IconData icon;
  const Ratio(this.name, this.label, this.hint, this.value, this.icon);
}

const List<Ratio> ratios = [
  Ratio('Vertical', '9:16', 'Shorts, Reels', 9 / 16, Icons.smartphone),
  Ratio('Landscape', '16:9', 'YouTube', 16 / 9, Icons.tv),
  Ratio('Square', '1:1', 'Posts', 1, Icons.crop_square),
  Ratio('Portrait', '4:5', 'Instagram', 4 / 5, Icons.crop_portrait),
];

class Xform {
  final Offset pos;
  final double scale;
  final double rotation;
  const Xform(this.pos, this.scale, this.rotation);
}

class Keyframe {
  final double time;
  final Xform x;
  final String? tag;
  const Keyframe(this.time, this.x, [this.tag]);
}

enum LayerKind { image, text, bubble }

class Layer {
  final LayerKind kind;
  File? file;
  String text;
  final double width;
  Offset pos;
  double scale;
  double rotation;
  bool flipped;
  double start = 0;
  double? end;
  final List<Keyframe> keys = [];

  Layer.image(File f,
      {required this.pos,
      required this.width,
      this.scale = 1,
      this.rotation = 0,
      this.flipped = false})
      : kind = LayerKind.image,
        file = f,
        text = '';

  Layer.text(String t,
      {required this.kind,
      required this.pos,
      required this.width,
      this.scale = 1,
      this.rotation = 0,
      this.flipped = false})
      : file = null,
        text = t;

  double endAt(double sceneDuration) => end ?? sceneDuration;

  bool visibleAt(double t, double sceneDuration) =>
      t >= start - 0.0001 && t <= endAt(sceneDuration) + 0.0001;

  Layer clone() {
    final c = kind == LayerKind.image
        ? Layer.image(file!,
            pos: pos,
            width: width,
            scale: scale,
            rotation: rotation,
            flipped: flipped)
        : Layer.text(text,
            kind: kind,
            pos: pos,
            width: width,
            scale: scale,
            rotation: rotation,
            flipped: flipped);
    c.start = start;
    c.end = end;
    c.keys.addAll(keys);
    return c;
  }

  Layer copyAt(Xform x, Offset shift) {
    final c = kind == LayerKind.image
        ? Layer.image(file!,
            pos: x.pos + shift,
            width: width,
            scale: x.scale,
            rotation: x.rotation,
            flipped: flipped)
        : Layer.text(text,
            kind: kind,
            pos: x.pos + shift,
            width: width,
            scale: x.scale,
            rotation: x.rotation,
            flipped: flipped);
    c.start = start;
    c.end = end;
    return c;
  }

  Xform at(double t) {
    if (keys.isEmpty) return Xform(pos, scale, rotation);
    if (t <= keys.first.time) return keys.first.x;
    if (t >= keys.last.time) return keys.last.x;
    for (var i = 0; i < keys.length - 1; i++) {
      final a = keys[i];
      final b = keys[i + 1];
      if (t >= a.time && t <= b.time) {
        final span = b.time - a.time;
        final u = span <= 0
            ? 1.0
            : Curves.easeInOut
                .transform(((t - a.time) / span).clamp(0.0, 1.0).toDouble());
        return Xform(
          Offset.lerp(a.x.pos, b.x.pos, u)!,
          a.x.scale + (b.x.scale - a.x.scale) * u,
          a.x.rotation + (b.x.rotation - a.x.rotation) * u,
        );
      }
    }
    return keys.last.x;
  }

  void setKey(double t, Xform x, {String? tag}) {
    final i = keys.indexWhere((k) => (k.time - t).abs() < 0.05);
    if (i >= 0) {
      keys[i] = Keyframe(keys[i].time, x, keys[i].tag);
    } else {
      keys.add(Keyframe(t, x, tag));
      keys.sort((a, b) => a.time.compareTo(b.time));
    }
  }
}
