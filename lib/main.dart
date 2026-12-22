import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

void main() => runApp(const SceneApp());

class SceneApp extends StatelessWidget {
  const SceneApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Scene Editor',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true),
        home: const ScenePage(),
      );
}

class Layer {
  final File file;
  Offset pos;
  double scale;
  double rotation;
  Layer(this.file,
      {this.pos = const Offset(80, 160), this.scale = 1, this.rotation = 0});
}

class ScenePage extends StatefulWidget {
  const ScenePage({super.key});
  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage> {
  final _picker = ImagePicker();
  File? _bg;
  final List<Layer> _layers = [];
  Layer? _selected;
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
    final layer = Layer(File(f.path));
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
              width: 150,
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
      appBar: AppBar(title: const Text('Scene Editor')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: ClipRect(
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
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Drag to move. Pinch to resize and rotate.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _pickBackground,
                    icon: const Icon(Icons.image),
                    label: const Text('Background'),
                  ),
                  FilledButton.icon(
                    onPressed: _addCharacter,
                    icon: const Icon(Icons.person_add),
                    label: const Text('Character'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _selected == null ? null : _deleteSelected,
                    icon: const Icon(Icons.delete),
                    label: const Text('Delete'),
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
