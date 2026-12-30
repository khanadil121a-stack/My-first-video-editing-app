import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'audio.dart';
import 'camera.dart';
import 'models.dart';

class SceneData {
  int ratioIndex;
  double duration;
  List<String> effects;
  File? bg;
  double bgScale;
  Offset bgOffset;
  double bgStart;
  double? bgEnd;
  List<Layer> layers;
  SceneCamera cam;
  List<AudioClip> audio;

  SceneData({
    required this.ratioIndex,
    required this.duration,
    required this.effects,
    required this.bg,
    required this.bgScale,
    required this.bgOffset,
    required this.layers,
    required this.cam,
    required this.audio,
    this.bgStart = 0,
    this.bgEnd,
  });
}

class ProjectInfo {
  final String name;
  final DateTime modified;
  const ProjectInfo(this.name, this.modified);
}

String safeName(String raw) {
  final s = raw.replaceAll(RegExp(r'[^A-Za-z0-9_\- ]'), '').trim();
  return s.isEmpty ? 'Scene' : s;
}

Future<Directory> _root() async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory('${docs.path}/scene_projects');
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

String _fileName(File f) => f.path.split(Platform.pathSeparator).last;

double _d(Object? v, [double def = 0]) => v is num ? v.toDouble() : def;

Future<List<ProjectInfo>> listProjects() async {
  final root = await _root();
  final out = <ProjectInfo>[];
  await for (final e in root.list()) {
    if (e is! Directory) continue;
    final j = File('${e.path}/project.json');
    if (!await j.exists()) continue;
    final name = e.path.split(Platform.pathSeparator).last;
    out.add(ProjectInfo(name, await j.lastModified()));
  }
  out.sort((a, b) => b.modified.compareTo(a.modified));
  return out;
}

Map<String, dynamic> _layerToMap(Layer l, String? fileName) => {
      'kind': l.kind.index,
      'file': fileName,
      'text': l.text,
      'width': l.width,
      'x': l.pos.dx,
      'y': l.pos.dy,
      'scale': l.scale,
      'rotation': l.rotation,
      'flipped': l.flipped,
      'start': l.start,
      'end': l.end,
      'keys': [
        for (final k in l.keys)
          {
            't': k.time,
            'x': k.x.pos.dx,
            'y': k.x.pos.dy,
            's': k.x.scale,
            'r': k.x.rotation,
            'g': k.tag,
          }
      ],
    };

Layer _layerFromMap(Map<String, dynamic> m, File? file) {
  final kind =
      LayerKind.values[((m['kind'] as num?)?.toInt() ?? 0).clamp(0, 2).toInt()];
  final pos = Offset(_d(m['x']), _d(m['y']));
  final width = _d(m['width'], 100);
  final scale = _d(m['scale'], 1);
  final rot = _d(m['rotation']);
  final flipped = m['flipped'] == true;
  Layer l;
  if (kind == LayerKind.image && file != null) {
    l = Layer.image(file,
        pos: pos,
        width: width,
        scale: scale,
        rotation: rot,
        flipped: flipped);
  } else {
    final k = kind == LayerKind.image ? LayerKind.text : kind;
    final t = kind == LayerKind.image
        ? '(missing image)'
        : ((m['text'] as String?) ?? '');
    l = Layer.text(t,
        kind: k,
        pos: pos,
        width: width,
        scale: scale,
        rotation: rot,
        flipped: flipped);
  }
  l.start = _d(m['start']);
  final e = m['end'];
  l.end = e is num ? e.toDouble() : null;
  for (final raw in ((m['keys'] as List?) ?? const [])) {
    final k = raw as Map<String, dynamic>;
    l.keys.add(Keyframe(
      _d(k['t']),
      Xform(Offset(_d(k['x']), _d(k['y'])), _d(k['s'], 1), _d(k['r'])),
      k['g'] as String?,
    ));
  }
  return l;
}

Future<void> saveProject(String rawName, SceneData d) async {
  final name = safeName(rawName);
  final root = await _root();
  final dir = Directory('${root.path}/$name');
  final media = Directory('${dir.path}/media');
  await media.create(recursive: true);
  var counter = 0;

  Future<File?> keep(File? f) async {
    if (f == null) return null;
    if (f.path.startsWith(media.path)) return f;
    if (!await f.exists()) return null;
    counter++;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return f.copy('${media.path}/${stamp}_${counter}_${_fileName(f)}');
  }

  d.bg = await keep(d.bg);
  for (final l in d.layers) {
    if (l.kind == LayerKind.image) l.file = await keep(l.file);
  }
  for (final c in d.audio) {
    final nf = await keep(c.file);
    if (nf != null) c.file = nf;
  }

  final used = <String>{};
  String? ref(File? f) {
    if (f == null) return null;
    if (!f.path.startsWith(media.path)) return null;
    final n = _fileName(f);
    used.add(n);
    return n;
  }

  final map = <String, dynamic>{
    'version': 2,
    'ratio': d.ratioIndex,
    'duration': d.duration,
    'effects': d.effects,
    'bg': ref(d.bg),
    'bgScale': d.bgScale,
    'bgX': d.bgOffset.dx,
    'bgY': d.bgOffset.dy,
    'bgStart': d.bgStart,
    'bgEnd': d.bgEnd,
    'layers': [for (final l in d.layers) _layerToMap(l, ref(l.file))],
    'camera': [
      for (final k in d.cam.keys)
        {'t': k.time, 'z': k.zoom, 'x': k.pan.dx, 'y': k.pan.dy}
    ],
    'audio': [
      for (final c in d.audio)
        {
          'file': ref(c.file),
          'name': c.name,
          'start': c.start,
          'volume': c.volume,
        }
    ],
  };
  await File('${dir.path}/project.json').writeAsString(jsonEncode(map));

  await for (final e in media.list()) {
    if (e is File && !used.contains(_fileName(e))) {
      try {
        await e.delete();
      } catch (_) {}
    }
  }
}

Future<SceneData?> loadProject(String rawName) async {
  final root = await _root();
  final dir = Directory('${root.path}/${safeName(rawName)}');
  final jf = File('${dir.path}/project.json');
  if (!await jf.exists()) return null;
  final m = jsonDecode(await jf.readAsString()) as Map<String, dynamic>;

  File? res(Object? n) {
    if (n is! String) return null;
    final f = File('${dir.path}/media/$n');
    return f.existsSync() ? f : null;
  }

  final layers = <Layer>[];
  for (final raw in ((m['layers'] as List?) ?? const [])) {
    final lm = raw as Map<String, dynamic>;
    layers.add(_layerFromMap(lm, res(lm['file'])));
  }

  final cam = SceneCamera();
  for (final raw in ((m['camera'] as List?) ?? const [])) {
    final k = raw as Map<String, dynamic>;
    cam.keys.add(CamKey(
      _d(k['t']),
      _d(k['z'], 1),
      Offset(_d(k['x']), _d(k['y'])),
    ));
  }

  final audio = <AudioClip>[];
  for (final raw in ((m['audio'] as List?) ?? const [])) {
    final a = raw as Map<String, dynamic>;
    final f = res(a['file']);
    if (f == null) continue;
    audio.add(AudioClip(
      f,
      (a['name'] as String?) ?? 'audio',
      start: _d(a['start']),
      volume: _d(a['volume'], 1),
    ));
  }

  final ratioIndex = ((m['ratio'] as num?)?.toInt() ?? 0)
      .clamp(0, ratios.length - 1)
      .toInt();
  final be = m['bgEnd'];

  return SceneData(
    ratioIndex: ratioIndex,
    duration: _d(m['duration'], 10),
    effects: [
      for (final e in ((m['effects'] as List?) ?? const [])) e.toString()
    ],
    bg: res(m['bg']),
    bgScale: _d(m['bgScale'], 1),
    bgOffset: Offset(_d(m['bgX']), _d(m['bgY'])),
    bgStart: _d(m['bgStart']),
    bgEnd: be is num ? be.toDouble() : null,
    layers: layers,
    cam: cam,
    audio: audio,
  );
}

Future<void> deleteProject(String rawName) async {
  final root = await _root();
  final dir = Directory('${root.path}/${safeName(rawName)}');
  if (await dir.exists()) await dir.delete(recursive: true);
}
