import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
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
  File? _bg;
  final List<Layer> _layers = [];
  Layer? _selected;
  Size _canvas = const Size(300, 500);
  double _duration = 10;
  double _t = 0;
  Offset _basePos = Offset.zero;
  Offset _startFocal = Offset.zero;
  double _baseScale = 1;
  double _baseRot = 0;

  static const _durations = [5.0, 10.0, 20.0, 30.0];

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
    setState(() => _bg = File(f.path));
  }

  Future<void> _addCharacter() async {
    final f = await _picker.pickImage(source: ImageSource.gallery);
    if (f == null) return;
    final w = math.min(_canvas.width, _canvas.height) * 0.4;
    final layer = Layer(
      File(f.path),
      width: w,
      pos: Offset(_canvas.width / 2 - w / 2, _canvas.height / 2 - w / 2),
    );
    setState(() {
      _layers.add(layer);
      _selected = layer;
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

  void _onScaleStart(Layer l, ScaleStartDetails d) {
    _ctrl.stop();
    final x = l.at(_t);
    _basePos = x.pos;
    _baseScale = x.scale;
    _baseRot = x.rotation;
    _startFocal = d.focalPoint;
    setState(() => _selected = l);
  }

  void _onScaleUpdate(Layer l, ScaleUpdateDetails d) {
    setState(() {
      l.pos = _basePos + (d.focalPoint - _startFocal);
      l.scale = (_baseScale * d.scale).clamp(0.2, 5.0).toDouble();
      l.rotation = _baseRot + d.rotation;
      if (l.keys.isNotEmpty) {
        l.setKey(_t, Xform(l.pos, l.scale, l.rotation));
      }
    });
  }

  Widget _buildLayer(Layer l) {
    final isSelected = identical(l, _selected);
    final x = l.at(_t);
    return Positioned(
      left: x.pos.dx,
      top: x.pos.dy,
      child: GestureDetector(
        onTap: () => setState(() => _selected = l),
        onScaleStart: (d) => _onScaleStart(l, d),
        onScaleUpdate: (d) => _onScaleUpdate(l, d),
        child: Transform.rotate(
          angle: x.rotation,
          child: Transform.scale(
            scale: x.scale,
            child: Container(
              width: l.width,
              decoration: BoxDecoration(
                border: Border.all(
                  color: isSelected ? Colors.amber : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Image.file(l.file, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  Widget _canvasView() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Center(
        child: AspectRatio(
          aspectRatio: _ratio.value,
          child: LayoutBuilder(
            builder: (context, c) {
              _canvas = Size(c.maxWidth, c.maxHeight);
              return ClipRect(
                child: GestureDetector(
                  onTap: () => setState(() => _selected = null),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _bg == null
                            ? Container(
                                color: Colors.grey.shade900,
                                alignment: Alignment.center,
                                child: const Text(
                                  'Tap "Background" to choose an image',
                                  textAlign: TextAlign.center,
                                ),
                              )
                            : Image.file(_bg!, fit: BoxFit.cover),
                      ),
                      ..._layers.map(_buildLayer),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _playRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(
        children: [
          IconButton.filled(
            onPressed: _togglePlay,
            icon: Icon(_ctrl.isAnimating ? Icons.pause : Icons.play_arrow),
          ),
          const SizedBox(width: 12),
          Text('${_t.toStringAsFixed(1)}s / ${_duration.toStringAsFixed(0)}s'),
          const Spacer(),
          PopupMenuButton<double>(
            icon: const Icon(Icons.timer),
            tooltip: 'Scene length',
            onSelected: _setDuration,
            itemBuilder: (_) => [
              for (final d in _durations)
                PopupMenuItem<double>(
                  value: d,
                  child: Text('${d.toStringAsFixed(0)} seconds'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toolRow() {
    final sel = _selected;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          ActionChip(
            avatar: const Icon(Icons.image, size: 18),
            label: const Text('Background'),
            onPressed: _pickBackground,
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.person_add, size: 18),
            label: const Text('Character'),
            onPressed: _addCharacter,
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.add_circle_outline, size: 18),
            label: const Text('Add key'),
            onPressed: sel == null ? null : _addKey,
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.remove_circle_outline, size: 18),
            label: const Text('Remove key'),
            onPressed:
                (sel == null || _nearestKey(sel) < 0) ? null : _removeKey,
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            enabled: sel != null,
            tooltip: 'Motion',
            onSelected: _applyMotion,
            itemBuilder: (_) => [
              for (final m in motionNames)
                PopupMenuItem<String>(value: m, child: Text(m)),
            ],
            child: const Chip(
              avatar: Icon(Icons.animation, size: 18),
              label: Text('Motion'),
            ),
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.delete, size: 18),
            label: const Text('Delete'),
            onPressed: sel == null ? null : _deleteSelected,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            Expanded(child: _canvasView()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TimelineBar(
                duration: _duration,
                time: _t,
                selected: _selected,
                onSeek: _seek,
              ),
            ),
            _playRow(),
            _toolRow(),
          ],
        ),
      ),
    );
  }
}
