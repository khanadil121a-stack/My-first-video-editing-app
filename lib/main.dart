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
              'Coming soon: keyframes, motions, camera moves and export.',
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

class Layer {
  final File file;
  Offset pos;
  double width;
  double scale;
  double rotation;
  Layer(this.file,
      {required this.pos,
      required this.width,
      this.scale = 1,
      this.rotation = 0});
}

class ScenePage extends StatefulWidget {
  final Ratio initialRatio;
  const ScenePage({super.key, required this.initialRatio});
  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage> {
  final _picker = ImagePicker();
  late Ratio _ratio = widget.initialRatio;
  File? _bg;
  final List<Layer> _layers = [];
  Layer? _selected;
  Size _canvas = const Size(300, 500);
  double _baseScale = 1;
  double _baseRotation = 0;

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

  Widget _buildLayer(Layer l) {
    final isSelected = identical(l, _selected);
    return Positioned(
      left: l.pos.dx,
      top: l.pos.dy,
      child: GestureDetector(
        onTap: () => setState(() => _selected = l),
        onScaleStart: (d) {
          _baseScale = l.scale;
          _baseRotation = l.rotation;
          setState(() => _selected = l);
        },
        onScaleUpdate: (d) => setState(() {
          l.pos += d.focalPointDelta;
          l.scale = (_baseScale * d.scale).clamp(0.2, 5.0).toDouble();
          l.rotation = _baseRotation + d.rotation;
        }),
        child: Transform.rotate(
          angle: l.rotation,
          child: Transform.scale(
            scale: l.scale,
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
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text(
                'Drag to move. Pinch to resize and rotate.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _pickBackground,
                      icon: const Icon(Icons.image),
                      label: const Text('Background'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _addCharacter,
                      icon: const Icon(Icons.person_add),
                      label: const Text('Character'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    onPressed: _selected == null ? null : _deleteSelected,
                    icon: const Icon(Icons.delete),
                    tooltip: 'Delete',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
