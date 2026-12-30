import 'dart:io';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'audio.dart';
import 'camera.dart';
import 'models.dart';
import 'motions.dart';
import 'project_store.dart';

class SceneController extends ChangeNotifier {
  SceneController(
    this.anim, {
    required this.ratio,
    this.projectName,
    SceneData? data,
  }) {
    if (data != null) {
      duration = data.duration;
      bg = data.bg;
      bgScale = data.bgScale;
      bgOffset = data.bgOffset;
      bgStart = data.bgStart;
      bgEnd = data.bgEnd;
      layers.addAll(data.layers);
      cam.keys.addAll(data.cam.keys);
      effects.addAll(data.effects);
      audio.addAll(data.audio);
      for (final c in audio) {
        _loadLen(c);
      }
    }
    anim.duration = Duration(milliseconds: (duration * 1000).round());
    anim.addListener(_tick);
    anim.addStatusListener(_status);
  }

  final AnimationController anim;
  Ratio ratio;
  String? projectName;
  File? bg;
  double bgScale = 1;
  Offset bgOffset = Offset.zero;
  double bgStart = 0;
  double? bgEnd;
  bool bgSel = false;
  final List<Layer> layers = [];
  Layer? selected;
  AudioClip? selAudio;
  final SceneCamera cam = SceneCamera();
  final Set<String> effects = <String>{};
  final List<AudioClip> audio = [];
  final Map<AudioClip, double> audioLen = {};
  Size canvas = const Size(300, 500);
  double duration = 10;
  double t = 0;
  bool dirty = false;

  bool _disposed = false;
  bool _saving = false;
  Offset _basePos = Offset.zero;
  Offset _startFocal = Offset.zero;
  double _baseScale = 1;
  double _baseRot = 0;
  double _gestZoom = 1;

  bool get hasContent => bg != null || layers.isNotEmpty || audio.isNotEmpty;

  bool get bgActive =>
      bg != null && t >= bgStart - 0.0001 && t <= (bgEnd ?? duration) + 0.0001;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void touch() {
    dirty = true;
    _notify();
  }

  void _tick() {
    t = anim.value * duration;
    _syncAudio();
    _notify();
  }

  void _status(AnimationStatus s) {
    if (s == AnimationStatus.completed) stopAudio();
    _notify();
  }

  void _syncAudio() {
    if (!anim.isAnimating) return;
    for (final c in audio) {
      if (!c.playing && t >= c.start) c.playFrom(t);
    }
  }

  Future<void> _loadLen(AudioClip c) async {
    try {
      await c.player.setSource(DeviceFileSource(c.file.path));
      final d = await c.player.getDuration();
      if (d != null) audioLen[c] = d.inMilliseconds / 1000.0;
    } catch (_) {}
    _notify();
  }

  void stopAudio() {
    for (final c in audio) {
      c.stop();
    }
  }

  void halt() {
    anim.stop();
    stopAudio();
  }

  void play() {
    stopAudio();
    anim.forward();
  }

  void seek(double s) {
    halt();
    t = s.clamp(0.0, duration).toDouble();
    anim.value = t / duration;
    _notify();
  }

  void togglePlay() {
    if (anim.isAnimating) {
      halt();
      _notify();
      return;
    }
    if (anim.value >= 1) anim.value = 0;
    play();
  }

  void setDuration(double sec) {
    halt();
    duration = sec;
    anim.duration = Duration(milliseconds: (sec * 1000).round());
    t = math.min(t, sec);
    anim.value = t / sec;
    touch();
  }

  void setRatio(Ratio r) {
    ratio = r;
    touch();
  }

  // ---------- adding things ----------

  void setBackground(File f) {
    bg = f;
    bgScale = 1;
    bgOffset = Offset.zero;
    bgStart = 0;
    bgEnd = null;
    bgSel = true;
    selected = null;
    selAudio = null;
    touch();
  }

  void addCharacter(File f) {
    final w = math.min(canvas.width, canvas.height) * 0.4;
    final layer = Layer.image(
      f,
      width: w,
      pos: Offset(canvas.width / 2 - w / 2, canvas.height / 2 - w / 2),
    );
    layer.start = t;
    layers.add(layer);
    selected = layer;
    bgSel = false;
    selAudio = null;
    touch();
  }

  void addText(String s, LayerKind kind) {
    final w = math.min(canvas.width, canvas.height) * 0.6;
    final layer = Layer.text(
      s,
      kind: kind,
      width: w,
      pos: Offset(canvas.width / 2 - w / 2, canvas.height / 2 - 30),
    );
    layer.start = t;
    layers.add(layer);
    selected = layer;
    bgSel = false;
    selAudio = null;
    touch();
  }

  void editText(Layer l, String s) {
    l.text = s;
    touch();
  }

  void addAudioClip(File f, String name) {
    final c = AudioClip(f, name, start: t);
    audio.add(c);
    _loadLen(c);
    touch();
  }

  void removeAudio(AudioClip c) {
    audio.remove(c);
    audioLen.remove(c);
    if (identical(selAudio, c)) selAudio = null;
    c.dispose();
    touch();
  }

  void audioChanged() => touch();

  // ---------- selection and editing ----------

  void selectLayer(Layer l) {
    selected = l;
    bgSel = false;
    selAudio = null;
    _notify();
  }

  void selectBg() {
    if (bg == null) return;
    selected = null;
    bgSel = true;
    selAudio = null;
    _notify();
  }

  void selectAudio(AudioClip c) {
    selected = null;
    bgSel = false;
    selAudio = c;
    _notify();
  }

  void clearSelection() {
    selected = null;
    bgSel = false;
    selAudio = null;
    _notify();
  }

  void onCanvasTap() {
    selAudio = null;
    if (bgSel) {
      bgSel = false;
    } else if (bg != null) {
      selected = null;
      bgSel = true;
    } else {
      selected = null;
    }
    _notify();
  }

  void deleteSelected() {
    final s = selected;
    if (s == null) return;
    layers.remove(s);
    selected = null;
    touch();
  }

  void toggleEffect(String n) {
    if (!effects.remove(n)) effects.add(n);
    touch();
  }

  void flipSelected() {
    final l = selected;
    if (l == null) return;
    l.flipped = !l.flipped;
    touch();
  }

  void copySelected() {
    final l = selected;
    if (l == null) return;
    final c = l.copyAt(l.at(t), const Offset(24, 24));
    layers.add(c);
    selected = c;
    touch();
  }

  void moveOrder(bool front) {
    final l = selected;
    if (l == null) return;
    final i = layers.indexOf(l);
    if (i < 0) return;
    if (front && i < layers.length - 1) {
      layers.removeAt(i);
      layers.insert(i + 1, l);
    } else if (!front && i > 0) {
      layers.removeAt(i);
      layers.insert(i - 1, l);
    }
    touch();
  }

  // ---------- keyframes, motions, camera ----------

  int nearestKey(Layer l) {
    var best = -1;
    var bd = 0.3;
    for (var i = 0; i < l.keys.length; i++) {
      final d = (l.keys[i].time - t).abs();
      if (d <= bd) {
        bd = d;
        best = i;
      }
    }
    return best;
  }

  void addKey() {
    final l = selected;
    if (l == null) return;
    halt();
    l.setKey(t, l.at(t));
    touch();
  }

  void removeKey() {
    final l = selected;
    if (l == null) return;
    final i = nearestKey(l);
    if (i < 0) return;
    final tag = l.keys[i].tag;
    final x = l.keys[i].x;
    if (tag == null) {
      l.keys.removeAt(i);
    } else {
      var a = i;
      var b = i;
      while (a > 0 && l.keys[a - 1].tag == tag) {
        a--;
      }
      while (b < l.keys.length - 1 && l.keys[b + 1].tag == tag) {
        b++;
      }
      l.keys.removeRange(a, b + 1);
    }
    if (l.keys.isEmpty) {
      l.pos = x.pos;
      l.scale = x.scale;
      l.rotation = x.rotation;
    }
    touch();
  }

  void applyMotion(String name) {
    final l = selected;
    if (l == null) return;
    halt();
    final dur = motionDurations[name] ?? 1.0;
    final start = math.max(0.0, math.min(t, duration - dur));
    final ks = [
      for (final k in buildMotion(name, start, l.at(start)))
        Keyframe(k.time, k.x, name)
    ];
    l.keys.removeWhere(
        (x) => x.time >= start - 0.001 && x.time <= start + dur + 0.001);
    l.keys.addAll(ks);
    l.keys.sort((a, b) => a.time.compareTo(b.time));
    anim.value = start / duration;
    play();
    touch();
  }

  void applyCamera(String name) {
    if (name == 'Reset camera') {
      cam.clear();
      touch();
      return;
    }
    halt();
    final dur = cameraDurations[name] ?? 1.5;
    final start = math.max(0.0, math.min(t, duration - dur));
    final ks = buildCameraMove(name, start, cam.at(start));
    cam.keys.removeWhere(
        (x) => x.time >= start - 0.001 && x.time <= start + dur + 0.001);
    cam.keys.addAll(ks);
    cam.keys.sort((a, b) => a.time.compareTo(b.time));
    anim.value = start / duration;
    play();
    touch();
  }

  // ---------- gestures and slider ----------

  void _commit(Layer l, Xform nx) {
    if (l.keys.isEmpty) {
      l.pos = nx.pos;
      l.scale = nx.scale;
      l.rotation = nx.rotation;
    } else {
      l.setKey(t, nx);
    }
  }

  Offset _clampBg(Offset o) {
    final mx = (bgScale - 1) * canvas.width / 2;
    final my = (bgScale - 1) * canvas.height / 2;
    return Offset(
      o.dx.clamp(-mx, mx).toDouble(),
      o.dy.clamp(-my, my).toDouble(),
    );
  }

  void gestureStart(ScaleStartDetails d) {
    halt();
    _startFocal = d.focalPoint;
    _gestZoom = cam.at(t).zoom;
    final l = selected;
    if (l != null) {
      final x = l.at(t);
      _basePos = x.pos;
      _baseScale = x.scale;
      _baseRot = x.rotation;
    } else if (bgSel) {
      _basePos = bgOffset;
      _baseScale = bgScale;
    }
  }

  void gestureUpdate(ScaleUpdateDetails d) {
    final z = _gestZoom <= 0 ? 1.0 : _gestZoom;
    final delta = (d.focalPoint - _startFocal) / z;
    final l = selected;
    if (l != null) {
      _commit(
        l,
        Xform(
          _basePos + delta,
          (_baseScale * d.scale).clamp(0.2, 5.0).toDouble(),
          _baseRot + d.rotation,
        ),
      );
      touch();
    } else if (bgSel) {
      bgScale = (_baseScale * d.scale).clamp(1.0, 5.0).toDouble();
      bgOffset = _clampBg(_basePos + delta);
      touch();
    }
  }

  double get sliderValue {
    final c = selAudio;
    if (c != null) return c.volume;
    final l = selected;
    if (l != null) return l.at(t).scale;
    if (bgSel) return bgScale;
    return 1.0;
  }

  void onSlider(double v) {
    final c = selAudio;
    if (c != null) {
      c.volume = v;
      touch();
      return;
    }
    final l = selected;
    if (l != null) {
      final x = l.at(t);
      _commit(l, Xform(x.pos, v, x.rotation));
      touch();
    } else if (bgSel) {
      bgScale = v;
      bgOffset = _clampBg(bgOffset);
      touch();
    }
  }

  // ---------- saving and exporting ----------

  SceneData buildData() => SceneData(
        ratioIndex: ratios.indexOf(ratio),
        duration: duration,
        effects: effects.toList(),
        bg: bg,
        bgScale: bgScale,
        bgOffset: bgOffset,
        bgStart: bgStart,
        bgEnd: bgEnd,
        layers: layers,
        cam: cam,
        audio: audio,
      );

  String _autoName() {
    final d = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return safeName(
        'Draft ${d.day}-${d.month} ${two(d.hour)}${two(d.minute)}${two(d.second)}');
  }

  Future<String?> saveDraft() async {
    if (!hasContent) return null;
    if (_saving) return projectName;
    _saving = true;
    try {
      final String name = projectName ?? _autoName();
      final data = buildData();
      await saveProject(name, data);
      projectName = name;
      bg = data.bg;
      dirty = false;
      _notify();
      return name;
    } finally {
      _saving = false;
    }
  }

  Future<void> exportSeek(double time) async {
    t = time.clamp(0.0, duration).toDouble();
    anim.value = t / duration;
    _notify();
    await WidgetsBinding.instance.endOfFrame;
  }

  void restoreAfterExport(Layer? sel, bool bgSelected, double time) {
    selected = sel;
    bgSel = bgSelected;
    t = time;
    anim.value = time / duration;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    anim.removeListener(_tick);
    anim.removeStatusListener(_status);
    for (final c in audio) {
      c.dispose();
    }
    super.dispose();
  }
}
