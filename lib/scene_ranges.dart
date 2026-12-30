import 'dart:math' as math;
import 'models.dart';
import 'scene_controller.dart';

const double _minLen = 0.2;

extension SceneRanges on SceneController {
  void moveLayerBy(Layer l, double dt) {
    final len = l.endAt(duration) - l.start;
    final ns =
        (l.start + dt).clamp(0.0, math.max(0.0, duration - len)).toDouble();
    l.start = ns;
    final ne = ns + len;
    l.end = ne >= duration - 0.05 ? null : ne;
    touch();
  }

  void trimLayerStart(Layer l, double dt) {
    final e = l.endAt(duration);
    l.start = (l.start + dt).clamp(0.0, e - _minLen).toDouble();
    touch();
  }

  void trimLayerEnd(Layer l, double dt) {
    final ne =
        (l.endAt(duration) + dt).clamp(l.start + _minLen, duration).toDouble();
    l.end = ne >= duration - 0.05 ? null : ne;
    touch();
  }

  void moveBgBy(double dt) {
    final len = (bgEnd ?? duration) - bgStart;
    final ns =
        (bgStart + dt).clamp(0.0, math.max(0.0, duration - len)).toDouble();
    bgStart = ns;
    final ne = ns + len;
    bgEnd = ne >= duration - 0.05 ? null : ne;
    touch();
  }

  void trimBgStart(double dt) {
    final e = bgEnd ?? duration;
    bgStart = (bgStart + dt).clamp(0.0, e - _minLen).toDouble();
    touch();
  }

  void trimBgEnd(double dt) {
    final ne =
        ((bgEnd ?? duration) + dt).clamp(bgStart + _minLen, duration).toDouble();
    bgEnd = ne >= duration - 0.05 ? null : ne;
    touch();
  }

  /// Splits the selected character/text at the playhead.
  /// Returns a message to show when nothing could be split.
  String? splitSelected() {
    final l = selected;
    if (l == null) {
      if (bgSel) return 'The background cannot be split yet.';
      return 'Select a character or text clip first.';
    }
    final e = l.endAt(duration);
    if (t <= l.start + _minLen || t >= e - _minLen) {
      return 'Move the playhead inside the clip, then tap Split.';
    }
    final c = l.clone();
    c.start = t;
    c.end = l.end;
    l.end = t;
    final i = layers.indexOf(l);
    layers.insert(i + 1, c);
    selected = c;
    touch();
    return null;
  }
}
