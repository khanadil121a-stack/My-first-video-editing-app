import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'audio.dart';
import 'bar_action.dart';
import 'canvas_view.dart';
import 'character_library.dart';
import 'controls.dart';
import 'export_overlay.dart';
import 'exporter.dart';
import 'models.dart';
import 'project_store.dart';
import 'scene_controller.dart';
import 'scene_dialogs.dart';
import 'scene_ranges.dart';
import 'timeline_panel.dart';

class ScenePage extends StatefulWidget {
  final Ratio initialRatio;
  final String? projectName;
  final SceneData? data;
  const ScenePage({
    super.key,
    required this.initialRatio,
    this.projectName,
    this.data,
  });
  @override
  State<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<ScenePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _picker = ImagePicker();
  final GlobalKey _canvasKey = GlobalKey();
  late final AnimationController _anim;
  late final SceneController _sc;
  ExportProgress? _exporting;
  Layer? _oldSel;
  bool _oldBg = false;
  double _oldT = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
    _sc = SceneController(
      _anim,
      ratio: widget.initialRatio,
      projectName: widget.projectName,
      data: widget.data,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_exporting == null && _sc.dirty) {
      _sc.saveDraft();
    }
    _sc.dispose();
    _anim.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        _exporting == null &&
        _sc.dirty) {
      _sc.saveDraft();
    }
  }

  // ---------- pickers and dialogs ----------

  Future<void> _pickBackground() async {
    final f = await _picker.pickImage(source: ImageSource.gallery);
    if (f == null) return;
    _sc.setBackground(File(f.path));
  }

  Future<void> _addCharacter() async {
    await showCharacterPicker(context, _sc.addCharacter);
  }

  Future<void> _addAudio() async {
    final group = XTypeGroup(
      label: 'Audio',
      extensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
      mimeTypes: ['audio/*'],
    );
    final f = await openFile(acceptedTypeGroups: [group]);
    if (f == null || !mounted) return;
    _sc.addAudioClip(File(f.path), f.name);
  }

  void _openAudio() {
    _sc.halt();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AudioSheet(
        clips: _sc.audio,
        playhead: _sc.t,
        onAdd: _addAudio,
        onChanged: _sc.audioChanged,
        onRemove: _sc.removeAudio,
      ),
    );
  }

  Future<void> _addText(LayerKind kind) async {
    final s = await askText(
      context,
      kind == LayerKind.bubble ? 'Hello!' : 'Your text',
    );
    if (s == null || s.trim().isEmpty || !mounted) return;
    _sc.addText(s.trim(), kind);
  }

  Future<void> _editText(Layer l) async {
    final s = await askText(context, l.text);
    if (s == null || s.trim().isEmpty || !mounted) return;
    _sc.editText(l, s.trim());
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

  void _onEdit(EditItem e) {
    final l = _sc.selected;
    if (l == null) return;
    switch (e) {
      case EditItem.flip:
        _sc.flipSelected();
        break;
      case EditItem.copy:
        _sc.copySelected();
        break;
      case EditItem.front:
        _sc.moveOrder(true);
        break;
      case EditItem.back:
        _sc.moveOrder(false);
        break;
      case EditItem.editText:
        _editText(l);
        break;
    }
  }

  void _split() {
    _sc.halt();
    final msg = _sc.splitSelected();
    if (msg != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  // ---------- save and export ----------

  Future<void> _save() async {
    _sc.halt();
    try {
      final name = await _sc.saveDraft();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            name == null ? 'Nothing to save yet' : 'Saved to Drafts: $name',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: $e')),
      );
    }
  }

  Future<void> _export() async {
    _sc.halt();
    final preset = await askExportPreset(
      context,
      duration: _sc.duration,
      audioCount: _sc.audio.length,
    );
    if (preset == null || !mounted) return;

    try {
      await _sc.saveDraft();
    } catch (_) {}
    if (!mounted) return;

    _oldSel = _sc.selected;
    _oldBg = _sc.bgSel;
    _oldT = _sc.t;
    _sc.clearSelection();

    final p = ExportProgress();
    setState(() => _exporting = p);
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;

    await exportScene(
      boundaryKey: _canvasKey,
      duration: _sc.duration,
      seekTo: _sc.exportSeek,
      p: p,
      preset: preset,
      audio: [
        for (final c in _sc.audio) ExportAudio(c.file.path, c.start, c.volume)
      ],
    );
  }

  void _closeExport() {
    _sc.restoreAfterExport(_oldSel, _oldBg, _oldT);
    setState(() => _exporting = null);
  }

  // ---------- build ----------

  Widget _scaffold() {
    final sc = _sc;
    final sel = sc.selected;
    final isAudio = sc.selAudio != null;
    final isBg = sel == null && sc.bgSel;
    final label = isAudio
        ? 'Volume'
        : (sel != null ? 'Size' : (isBg ? 'BG zoom' : 'Select item'));
    final info = sel == null ? '' : '  •  ${sel.keys.length} keys';
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: Text(
          sc.projectName ?? 'New video',
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          BarAction(
            icon: Icons.movie_creation_outlined,
            label: 'Export',
            onTap: _export,
          ),
          BarAction(icon: Icons.save, label: 'Save', onTap: _save),
          BarAction(
            icon: Icons.library_music,
            label: 'Audio',
            onTap: _openAudio,
          ),
          PopupMenuButton<Ratio>(
            tooltip: 'Change format',
            onSelected: sc.setRatio,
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
            child: BarActionFace(
              icon: Icons.aspect_ratio,
              label: sc.ratio.label,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SceneCanvas(
                captureKey: _canvasKey,
                aspect: sc.ratio.value,
                bg: sc.bg,
                bgActive: sc.bgActive,
                bgScale: sc.bgScale,
                bgOffset: sc.bgOffset,
                bgSelected: sc.bgSel,
                layers: sc.layers,
                selected: sc.selected,
                time: sc.t,
                duration: sc.duration,
                cam: sc.cam.at(sc.t),
                effects: sc.effects,
                onSize: (s) => sc.canvas = s,
                onTap: sc.onCanvasTap,
                onLayerTap: sc.selectLayer,
                onScaleStart: sc.gestureStart,
                onScaleUpdate: sc.gestureUpdate,
              ),
            ),
            SizeRow(
              label: label,
              value: sc.sliderValue,
              min: isAudio ? 0.0 : (isBg ? 1.0 : 0.2),
              max: isAudio ? 1.0 : 5.0,
              enabled: sel != null || isBg || isAudio,
              onChanged: sc.onSlider,
            ),
            TimelinePanel(sc: sc, onSplit: _split),
            PlayRow(
              playing: _anim.isAnimating,
              time: sc.t,
              duration: sc.duration,
              info: info,
              onToggle: sc.togglePlay,
              onLength: sc.setDuration,
            ),
            ToolRow(
              hasLayer: sel != null,
              hasText: sel != null && sel.kind != LayerKind.image,
              canRemoveKey: sel != null && sc.nearestKey(sel) >= 0,
              effects: sc.effects,
              onAdd: _onAdd,
              onEdit: _onEdit,
              onAddKey: sc.addKey,
              onRemoveKey: sc.removeKey,
              onDelete: sc.deleteSelected,
              onMotion: sc.applyMotion,
              onCamera: sc.applyCamera,
              onEffect: sc.toggleEffect,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _exporting == null,
      child: Stack(
        children: [
          ListenableBuilder(
            listenable: _sc,
            builder: (context, _) => _scaffold(),
          ),
          if (_exporting != null)
            Positioned.fill(
              child: ExportOverlay(
                progress: _exporting!,
                onClose: _closeExport,
              ),
            ),
        ],
      ),
    );
  }
}
