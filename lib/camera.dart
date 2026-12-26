import 'dart:math' as math;
import 'package:flutter/material.dart';

class CamKey {
  final double time;
  final double zoom;
  final Offset pan;
  const CamKey(this.time, this.zoom, this.pan);
}

class CamState {
  final double zoom;
  final Offset pan;
  const CamState(this.zoom, this.pan);
}

Offset _limitPan(double zoom, Offset p) {
  final m = math.max(0.0, (zoom - 1) / 2);
  return Offset(p.dx.clamp(-m, m).toDouble(), p.dy.clamp(-m, m).toDouble());
}

class SceneCamera {
  final List<CamKey> keys = [];

  void clear() => keys.clear();

  CamState at(double t) {
    if (keys.isEmpty) return const CamState(1.0, Offset.zero);
    if (t <= keys.first.time) {
      return CamState(keys.first.zoom, _limitPan(keys.first.zoom, keys.first.pan));
    }
    if (t >= keys.last.time) {
      return CamState(keys.last.zoom, _limitPan(keys.last.zoom, keys.last.pan));
    }
    for (var i = 0; i < keys.length - 1; i++) {
      final a = keys[i];
      final b = keys[i + 1];
      if (t >= a.time && t <= b.time) {
        final span = b.time - a.time;
        final u = span <= 0
            ? 1.0
            : Curves.easeInOut
                .transform(((t - a.time) / span).clamp(0.0, 1.0).toDouble());
        final z = a.zoom + (b.zoom - a.zoom) * u;
        final p = Offset.lerp(a.pan, b.pan, u)!;
        return CamState(z, _limitPan(z, p));
      }
    }
    return const CamState(1.0, Offset.zero);
  }
}

const List<String> cameraMoves = [
  'Zoom in',
  'Zoom out',
  'Pan left',
  'Pan right',
  'Pan up',
  'Pan down',
  'Shake',
  'Reset camera',
];

const Map<String, double> cameraDurations = {
  'Zoom in': 1.5,
  'Zoom out': 1.5,
  'Pan left': 1.5,
  'Pan right': 1.5,
  'Pan up': 1.5,
  'Pan down': 1.5,
  'Shake': 0.6,
};

List<CamKey> buildCameraMove(String name, double start, CamState b) {
  CamKey k(double dt, {double z = 1, Offset p = Offset.zero}) => CamKey(
        start + dt,
        math.min(4.0, math.max(1.0, b.zoom * z)),
        b.pan + p,
      );

  return switch (name) {
    'Zoom in' => [k(0), k(1.5, z: 1.4)],
    'Zoom out' => [k(0), k(1.5, z: 1 / 1.4)],
    'Pan left' => [k(0), k(1.5, z: 1.3, p: const Offset(0.12, 0))],
    'Pan right' => [k(0), k(1.5, z: 1.3, p: const Offset(-0.12, 0))],
    'Pan up' => [k(0), k(1.5, z: 1.3, p: const Offset(0, 0.12))],
    'Pan down' => [k(0), k(1.5, z: 1.3, p: const Offset(0, -0.12))],
    'Shake' => [
        k(0),
        k(0.08, z: 1.1, p: const Offset(0.03, 0.01)),
        k(0.16, z: 1.1, p: const Offset(-0.03, -0.02)),
        k(0.24, z: 1.1, p: const Offset(0.025, -0.01)),
        k(0.32, z: 1.1, p: const Offset(-0.03, 0.02)),
        k(0.40, z: 1.1, p: const Offset(0.02, 0.01)),
        k(0.48, z: 1.1, p: const Offset(-0.02, -0.015)),
        k(0.6),
      ],
    _ => <CamKey>[],
  };
}
