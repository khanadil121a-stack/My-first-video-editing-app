import 'dart:math' as math;
import 'package:flutter/material.dart';

const List<String> effectNames = [
  'Vignette',
  'Red tint',
  'Flicker',
  'Darken',
];

class EffectsOverlay extends StatelessWidget {
  final Set<String> active;
  final double time;
  const EffectsOverlay({super.key, required this.active, required this.time});

  @override
  Widget build(BuildContext context) {
    final layers = <Widget>[];
    if (active.contains('Darken')) {
      layers.add(Container(color: const Color.fromRGBO(0, 0, 0, 0.35)));
    }
    if (active.contains('Red tint')) {
      layers.add(Container(color: const Color.fromRGBO(180, 0, 0, 0.25)));
    }
    if (active.contains('Vignette')) {
      layers.add(Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            radius: 0.9,
            colors: [
              Color.fromRGBO(0, 0, 0, 0.0),
              Color.fromRGBO(0, 0, 0, 0.85),
            ],
            stops: [0.45, 1.0],
          ),
        ),
      ));
    }
    if (active.contains('Flicker')) {
      final f = math.sin(time * 41.0) +
          math.sin(time * 17.3) +
          math.sin(time * 7.1);
      final dark = f > 1.4 ? 0.7 : (f > 0.9 ? 0.3 : 0.0);
      if (dark > 0) {
        layers.add(Container(color: Color.fromRGBO(0, 0, 0, dark)));
      }
    }
    return IgnorePointer(
      child: Stack(fit: StackFit.expand, children: layers),
    );
  }
}
