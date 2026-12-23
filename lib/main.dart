import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

void main() => runApp(const SceneApp());

class SceneApp extends StatelessWidget {
  const SceneApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Scene Studio',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.deepPurple,
            brightness: Brightness.dark,
          ),
        ),
        home: const HomePage(),
      );
}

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

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _open(BuildContext context, Ratio r) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ScenePage(initialRatio: r)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: [cs.primaryContainer, cs.surfaceContainerHighest],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.movie_creation_outlined,
                      size: 40, color: cs.primary),
                  const SizedBox(height: 16),
                  const Text(
                    'Scene Studio',
                    style:
                        TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Build animated scenes with your own characters and backgrounds.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Create a new scene',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Choose a format to start',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
              children: [
                for (final r in ratios)
                  _RatioCard(ratio: r, onTap: () => _open(context, r)),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Coming soon: camera moves, sound and export.',
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatioCard extends StatelessWidget {
  final Ratio ratio;
  final VoidCallback onTap;
  const _RatioCard({required this.ratio, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Center(
                  child: SizedBox(
                    height: 64,
                    child: AspectRatio(
                      aspectRatio: ratio.value,
                      child: Container(
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: cs.primary, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ratio.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                '${ratio.label} • ${ratio.hint}',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Xform {
  final Offset pos;
  final double scale;
  final double rotation;
  const Xform(this.pos, this.scale, this.rotation);
}

class Keyframe {
  final double time;
  final Xform x;
  const Keyframe(this.time, this.x);
}

class Layer {
  final File file;
  final double width;
  Offset pos;
  double scale;
  double rotation;
  final List<Keyframe> keys = [];

  Layer(this.file,
      {required this.pos,
      required this.width,
      this.scale = 1,
      this.rotation = 0});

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

  void setKey(double t, Xform x) {
    final i = keys.indexWhere((k) => (k.time - t).abs() < 0.05);
    if (i >= 0) {
      keys[i] = Keyframe(keys[i].time, x);
    } else {
      keys.add(Keyframe(t, x));
      keys.sort((a, b) => a.time.compareTo(b.time));
    }
  }
}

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

  static const _motions = ['Bounce', 'Jump', 'Shake', 'Float', 'Zoom in', 'Spin'];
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
    const durs = {
      'Bounce': 1.0,
      'Jump': 0.8,
      'Shake': 0.6,
      'Float': 2.0,
      'Zoom in': 1.0,
      'Spin': 1.0,
    };
    final dur = durs[name] ?? 1.0;
    final start = math.max(0.0, math.min(_t, _duration - dur));
    final b = l.at(start);
    Keyframe k(double dt,
            {Offset d = Offset.zero, double s = 1, double r = 0}) =>
        Keyframe(start + dt, Xform(b.pos + d, b.scale * s, b.rotation + r));
    final ks = switch (name) {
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

  Widget _timeline() {
    final cs = Theme.of(context).colorScheme;
    final sel = _selected;
    return SizedBox(
      height: 44,
      child: LayoutBuilder(
        builder: (context, c) {
          const pad = 10.0;
          final w = c.maxWidth - pad * 2;
          double xOf(double t) => pad + (t / _duration) * w;
          void seekAt(double dx) =>
              _seek(((dx - pad) / w).clamp(0.0, 1.0) * _duration);
          final step = _duration > 10 ? 5 : 1;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => seekAt(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                for (var s = 0; s <= _duration; s += step)
                  Positioned(
                    left: xOf(s.toDouble()) - 0.5,
                    top: 0,
                    child:
                        Container(width: 1, height: 8, color: cs.outline),
                  ),
                if (sel == null)
                  Center(
                    child: Text(
                      'Select a character to see its keyframes',
                      style: TextStyle(
                          fontSize: 11, color: cs.onSurfaceVariant),
                    ),
                  ),
                if (sel != null)
                  for (final k in sel.keys)
                    Positioned(
                      left: xOf(k.time) - 6,
                      top: 16,
                      child: Transform.rotate(
                        angle: math.pi / 4,
                        child: Container(
                            width: 12, height: 12, color: Colors.amber),
                      ),
                    ),
                Positioned(
                  left: xOf(_t) - 1,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: cs.primary),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sel = _selected;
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
              child: Padding(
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
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _timeline(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Row(
                children: [
                  IconButton.filled(
                    onPressed: _togglePlay,
                    icon: Icon(
                        _ctrl.isAnimating ? Icons.pause : Icons.play_arrow),
                  ),
                  const SizedBox(width: 12),
                  Text(
                      '${_t.toStringAsFixed(1)}s / ${_duration.toStringAsFixed(0)}s'),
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
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.image, size: 18),
                    label: const Text('Background'),
                    onPressed: _pickBackground,
                  ),
                           ActionChip(
                    avatar: const Icon(Icons.image, size: 18),
                    label: const Text('Background'),
                    onPressed: _pickBackground,
                  ),  
