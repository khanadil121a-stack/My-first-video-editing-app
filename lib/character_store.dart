import 'dart:io';
import 'package:path_provider/path_provider.dart';

class LibraryCharacter {
  final File file;
  final DateTime added;
  const LibraryCharacter(this.file, this.added);
}

Future<Directory> _charDir() async {
  final docs = await getApplicationDocumentsDirectory();
  final d = Directory('${docs.path}/characters');
  if (!await d.exists()) await d.create(recursive: true);
  return d;
}

Future<List<LibraryCharacter>> listCharacters() async {
  final d = await _charDir();
  final out = <LibraryCharacter>[];
  await for (final e in d.list()) {
    if (e is File && e.path.toLowerCase().endsWith('.png')) {
      out.add(LibraryCharacter(e, await e.lastModified()));
    }
  }
  out.sort((a, b) => b.added.compareTo(a.added));
  return out;
}

Future<int> importCharacters(List<File> files) async {
  final d = await _charDir();
  var n = 0;
  for (final f in files) {
    try {
      if (!await f.exists()) continue;
      final stamp = DateTime.now().microsecondsSinceEpoch;
      await f.copy('${d.path}/c_${stamp}_$n.png');
      n++;
    } catch (_) {}
  }
  return n;
}

Future<void> deleteCharacter(File f) async {
  try {
    await f.delete();
  } catch (_) {}
}
