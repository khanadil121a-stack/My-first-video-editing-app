import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'camera.dart';
import 'canvas_view.dart';
import 'controls.dart';
import 'models.dart';
import 'motions.dart';
import 'timeline.dart';

class ScenePage extends StatefulWidget {
  final Ratio initialRatio;
  const ScenePage({super.key, required this.initialRatio});
  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage>
    with SingleTickerProviderStateMixin {
  final _picker = ImagePicker();
  late Ratio _ratio = widget.initialRatio;
  late final AnimationController _ctrl;
  final SceneCamera _cam = SceneCamera();
  final Set<String> _effects = <String>{};
  File? _bg;
  double _bgScale = 1;
  Offset _bgOffset = Offset.zero;
  bool _bgSel = false;
  final List<Layer> _layers = [];
  Layer? _selected;
  Size _canvas = const Size(300, 500);
  double _duration = 10;
  double _t = 0;
  Offset _basePos = Offset.zero;
  Offset _startFocal = Offset.zero;
  double _baseScale = 1;
  double _baseRot = 0;
  double _gestZoom = 1;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(seconds: 10))
      ..addListener(() {
        if (!mounted) return;
        setState(() => _t = _ctrl.value * _duration);
      })
      ..addStatusListener((_) {
        if (mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _pickBackground() async {
    final f = await _picker.pickImage(source: ImageSource.gallery);
    if (f == null) return;
    setState(() {
      _bg = File(f.path);
      _bgScale = 1;
      _bgOffset = Offset.zero;
      _bgSel = true;
      _selected = null;
    });
  }

  Future<void> _addCharacter() async {
    final f = await _picker.pickImage(source: ImageSource.gallery);
    if (f == null) return;
    final w = math.min(_canvas.width, _canvas.height) * 0.4;
    final layer = Layer.image(
      File(f.path),
      width: w,
      pos: Offset(_canvas.width / 2 - w / 2, _canvas.height / 2 - w / 2),
    );
    setState(() {
      _layers.add(layer);
      _selected = layer;
      _bgSel = false;
    });
  }

  Future<String?> _askText(String initial) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter text'),
        content: TextField(
          controller: c,
          autofocus: true,
          minLines: 1,
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _addText(LayerKind kind) async {
    final s = await _askText(kind == LayerKind.bubble ? 'Hello!' : 'Your text');
    if (s == null || s.trim().isEmpty || !mounted) return;
    final w = math.min(_canvas.width, _canvas.height) * 0.6;
    final layer = Layer.text(
      s.trim(),
      kind: kind,
      width: w,
      pos: Offset(_canvas.width / 2 - w / 2, _canvas.height / 2 - 30),
    );
    setState(() {
      _layers.add(layer);
      _selected = layer;
      _bgSel = false;
    });
  }

  Future<void> _editText(Layer l) async {
    final s = await _askText(l.text);
    if (s == null || s.trim().isEmpty || !mounted) return;
    setState(() => l.text = s.trim());
  }

  void _onAdd(AddItem a) {
    switch (a) {
      case AddItem.background:
        _pickBackground();
        break;
      case AddItem.character:
        _addCharacter();
        break;
      case AddItem.text:
        _addText(LayerKind.text);
        break;
      case AddItem.bubble:
        _addText(LayerKind.bubble);
        break;
    }
  }

  void _moveOrder(bool front) {
    final l = _selected;
    if (l == null) return;
    final i = _layers.indexOf(l);
    if (i < 0) return;
    setState(() {
      if (front && i < _layers.length - 1) {
        _layers.removeAt(i);
        _layers.insert(i + 1, l);
      } else if (!front && i > 0) {
        _layers.removeAt(i);
        _layers.insert(i - 1, l);
      }
    });
  }

  void _onEdit(EditItem e) {
    final l = _selected;
    if (l == null) return;
    switch (e) {
      case EditItem.flip:
        setState(() => l.flipped = !l.flipped);
        break;
      case EditItem.copy:
        final c = l.copyAt(l.at(_t), const Offset(24, 24));
        setState(() {
          _layers.add(c);
          _selected = c;
        });
        break;
      case EditItem.front:
        _moveOrder(true);
        break;
      case EditItem.back:
        _moveOrder(false);
        break;
      case EditItem.editText:
        _editText(l);
        break;
    }
  }

  void _selectLayer(Layer l) {
    setState(() {
      _selected = l;
      _bgSel = false;
    });
  }

  void _onCanvasTap() {
    setState(() {
      if (_bgSel) {
        _bgSel = false;
      } else if (_bg != null) {
        _selected = null;
        _bgSel = true;
      } else {
        _selected = null;
      }
    });
  }

  void _deleteSelected() {
    final s = _selected;
    if (s == null) return;
    setState(() {
      _layers.remove(s);
      _selected = null;
    });
  }

  void _toggleEffect(String n) {
    setState(() {
      if (!_effects.remove(n)) _effects.add(n);
    });
  }

  void _seek(double s) {
    _ctrl.stop();
    _t = s.clamp(0.0, _duration).toDouble();
    _ctrl.value = _t / _duration;
    setState(() {});
  }

  void _togglePlay() {
    if (_ctrl.isAnimating) {
      _ctrl.stop();
      setState(() {});
      return;
    }
    if (_ctrl.value >= 1) _ctrl.value = 0;
    _ctrl.forward();
  }

  void _setDuration(double sec) {
    _ctrl.stop();
    _duration = sec;
    _ctrl.duration = Duration(milliseconds: (sec * 1000).round());
    _t = math.min(_t, sec);
    _ctrl.value = _t / sec;
    setState(() {});
  }

  int _nearestKey(Layer l) {
    var best = -1;
    var bd = 0.3;
    for (var i = 0; i < l.keys.length; i++) {
      final d = (l.keys[i].time - _t).abs();
      if (d <= bd) {
        bd = d;
        best = i;
      }
    }
    return best;
  }

  void _addKey() {
    final l = _selected;
    if (l == null) return;
    _ctrl.stop();
    setState(() => l.setKey(_t, l.at(_t)));
  }

  void _removeKey() {
    final l = _selected;
    if (l == null) return;
    final i = _nearestKey(l);
    if (i < 0) return;
    setState(() {
      final x = l.keys[i].x;
      l.keys.removeAt(i);
      if (l.keys.isEmpty) {
        l.pos = x.pos;
        l.scale = x.scale;
        l.rotation = x.rotation;
      }
    });
  }

  void _applyMotion(String name) {
    final l = _selected;
    if (l == null) return;
    _ctrl.stop();
    final dur = motionDurations[name] ?? 1.0;
    final start = math.max(0.0, math.min(_t, _duration - dur));
    final ks = buildMotion(name, start, l.at(start));
    setState(() {
      l.keys.removeWhere(
          (x) => x.time >= start - 0.001 && x.time <= start + dur + 0.001);
      l.keys.addAll(ks);
      l.keys.sort((a, b) => a.time.compareTo(b.time));
    });
    _ctrl.value = start / _duration;
    _ctrl.forward();
  }

  void _applyCamera(String name) {
    if (name == 'Reset camera') {
      setState(() => _cam.clear());
      return;
    }
    _ctrl.stop();
    final dur = cameraDurations[name] ?? 1.5;
    final start = math.max(0.0, math.min(_t, _duration - dur));
    final ks = buildCameraMove(name, start, _cam.at(start));
    setState(() {
      _cam.keys.removeWhere(
          (x) => x.time >= start - 0.001 && x.time <= start + dur + 0.001);
      _cam.keys.addAll(ks);
      _cam.keys.sort((a, b) => a.time.compareTo(b.time));
    });
    _ctrl.value = start / _duration;
    _ctrl.forward();
  }

  void _commit(Layer l, Xform nx) {
    if (l.keys.isEmpty) {
      l.pos = nx.pos;
      l.scale = nx.scale;
      l.rotation = nx.rotation;
    } else {
      l.setKey(_t, nx);
    }
  }

  Offset _clampBg(Offset o) {
    final mx = (_bgScale - 1) * _canvas.width / 2;
    final my = (_bgScale - 1) * _canvas.height / 2;
    return Offset(
      o.dx.clamp(-mx, mx).toDouble(),
      o.dy.clamp(-my, my).toDouble(),
    );
  }

  void _onCanvasScaleStart(ScaleStartDetails d) {
    _ctrl.stop();
    _startFocal = d.focalPoint;
    _gestZoom = _cam.at(_t).zoom;
    final l = _selected;
    if (l != null) {
      final x = l.at(_t);
      _basePos = x.pos;
      _baseScale = x.scale;
      _baseRot = x.rotation;
    } else if (_bgSel) {
      _basePos = _bgOffset;
      _baseScale = _bgScale;
    }
  }

  void _onCanvasScaleUpdate(ScaleUpdateDetails d) {
    final z = _gestZoom <= 0 ? 1.0 : _gestZoom;
    final delta = (d.focalPoint - _startFocal) / z;
    final l = _selected;
    if (l != null) {
      setState(() => _commit(
            l,
            Xform(
              _basePos + delta,
              (_baseScale * d.scale).clamp(0.2, 5.0).toDouble(),
              _baseRot + d.rotation,
            ),
          ));
    } else if (_bgSel) {
      setState(() {
        _bgScale = (_baseScale * d.scale).clamp(1.0, 5.0).toDouble();
        _bgOffset = _clampBg(_basePos + delta);
      });
    }
  }

  double get _sliderValue {
    final l = _selected;
    if (l != null) return l.at(_t).scale;
    if (_bgSel) return _bgScale;
    return 1.0;
  }

  void _onSlider(double v) {
    final l = _selected;
    if (l != null) {
      final x = l.at(_t);
      setState(() => _commit(l, Xform(x.pos, v, x.rotation)));
    } else if (_bgSel) {
      setState(() {
        _bgScale = v;
        _bgOffset = _clampBg(_bgOffset);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sel = _selected;
    final isBg = sel == null && _bgSel;
    final label = sel != null ? 'Size' : (isBg ? 'BG zoom' : 'Select item');
    final info = sel == null ? '' : '  •  ${sel.keys.length} keys';
    return Scaffold(
      appBar: AppBar(
        title: Text('Scene  •  ${_ratio.label}'),
        actions: [
          PopupMenuButton<Ratio>(
            icon: const Icon(Icons.aspect_ratio),
            tooltip: 'Change format',
            onSelected: (r) => setState(() => _ratio = r),
            itemBuilder: (_) => [
              for (final r in ratios)
                PopupMenuItem<Ratio>(
                  value: r,
                  child: Row(
                    children: [
                      Icon(r.icon, size: 20),
                      const SizedBox(width: 12),
                      Text('${r.name}  ${r.label}'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SceneCanvas(
                aspect: _ratio.value,
                bg: _bg,
                bgScale: _bgScale,
                bgOffset: _bgOffset,
                bgSelected: _bgSel,
                layers: _layers,
                selected: _selected,
                time: _t,
                cam: _cam.at(_t),
                effects: _effects,
                onSize: (s) => _canvas = s,
                onTap: _onCanvasTap,
                onLayerTap: _selectLayer,
                onScaleStart: _onCanvasScaleStart,
                onScaleUpdate: _onCanvasScaleUpdate,
              ),
            ),
            SizeRow(
              label: label,
              value: _sliderValue,
              min: isBg ? 1.0 : 0.2,
              max: 5.0,
              enabled: sel != null || isBg,
              onChanged: _onSlider,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TimelineBar(
                duration: _duration,
                time: _t,
                layers: _layers,
                selected: _selected,
                cam: _cam,
                onSeek: _seek,
              ),
            ),
            PlayRow(
              playing: _ctrl.isAnimating,
              time: _t,
              duration: _duration,
              info: info,
              onToggle: _togglePlay,
              onLength: _setDuration,
            ),
            ToolRow(
              hasLayer: sel != null,
              hasText: sel != null && sel.kind != LayerKind.image,
              canRemoveKey: sel != null && _nearestKey(sel) >= 0,
              effects: _effects,
              onAdd: _onAdd,
              onEdit: _onEdit,
              onAddKey: _addKey,
              onRemoveKey: _removeKey,
              onDelete: _deleteSelected,
              onMotion: _applyMotion,
              onCamera: _applyCamera,
              onEffect: _toggleEffect,
            ),
          ],
        ),
      ),
    );
  }
}
