import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'models.dart';

const List<String> motionNames = [
  'Bounce',
  'Jump',
  'Shake',
  'Float',
  'Zoom in',
  'Spin',
];

const Map<String, double> motionDurations = {
  'Bounce': 1.0,
  'Jump': 0.8,
  'Shake': 0.6,
  'Float': 2.0,
  'Zoom in': 1.0,
  'Spin': 1.0,
};

List<Keyframe> buildMotion(String name, double start, Xform b) {
  Keyframe k(double dt,
          {Offset d = Offset.zero, double s = 1, double r = 0}) =>
      Keyframe(start + dt, Xform(b.pos + d, b.scale * s, b.rotation + r));

  return switch (name) {
    'Bounce' => [
        k(0),
        k(0.25, d: const Offset(0, -40)),
        k(0.5),
        k(0.75, d: const Offset(0, -20)),
        k(1.0),
      ],
    'Jump' => [
        k(0),
        k(0.4, d: const Offset(0, -120)),
        k(0.8),
      ],
    'Shake' => [
        k(0),
        k(0.1, d: const Offset(14, 0)),
        k(0.2, d: const Offset(-14, 0)),
        k(0.3, d: const Offset(14, 0)),
        k(0.4, d: const Offset(-14, 0)),
        k(0.5, d: const Offset(10, 0)),
        k(0.6),
      ],
    'Float' => [
        k(0),
        k(1.0, d: const Offset(0, -20)),
        k(2.0),
      ],
    'Zoom in' => [
        k(0),
        k(1.0, s: 1.5),
      ],
    'Spin' => [
        k(0),
        k(1.0, r: 2 * math.pi),
      ],
    _ => <Keyframe>[],
  };
}
