import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'character_store.dart';

class CharacterGrid extends StatefulWidget {
  final void Function(File file)? onPick;
  const CharacterGrid({super.key, this.onPick});

  @override
  State<CharacterGrid> createState() => _CharacterGridState();
}

class _CharacterGridState extends State<CharacterGrid> {
  List<LibraryCharacter> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await listCharacters();
    if (!mounted) return;
    setState(() {
      _items = l;
      _loading = false;
    });
  }

  Future<void> _import() async {
    final picked = await ImagePicker().pickMultiImage();
    if (picked.isEmpty) return;
    final n = await importCharacters([for (final x in picked) File(x.path)]);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$n character(s) added to your library')),
    );
  }

  Future<void> _confirmDelete(LibraryCharacter c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete character?'),
        content: const Text(
          'It will be removed from your library. Videos you already saved keep their own copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await deleteCharacter(c.file);
    await _load();
  }

  Widget _importTile(ColorScheme cs) {
    return InkWell(
      onTap: _import,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cs.primary, width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate_outlined,
                color: cs.primary, size: 32),
            const SizedBox(height: 6),
            Text(
              'Import',
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(LibraryCharacter c, ColorScheme cs) {
    return InkWell(
      onTap: widget.onPick == null ? null : () => widget.onPick!(c.file),
      onLongPress: () => _confirmDelete(c),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Image.file(
          c.file,
          fit: BoxFit.contain,
          cacheWidth: 300,
          errorBuilder: (context, error, stack) =>
              const Icon(Icons.broken_image),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Your library is empty. Tap Import and choose transparent PNG characters from your gallery.',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: _items.length + 1,
            itemBuilder: (context, i) =>
                i == 0 ? _importTile(cs) : _tile(_items[i - 1], cs),
          ),
        ),
      ],
    );
  }
}

Future<void> showCharacterPicker(
  BuildContext context,
  void Function(File file) onPick,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.7,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Characters',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tap a character to add it. Long-press to delete.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: CharacterGrid(
                onPick: (f) {
                  Navigator.pop(ctx);
                  onPick(f);
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class CharacterLibraryPage extends StatelessWidget {
  const CharacterLibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My characters')),
      body: const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CharacterGrid(),
        ),
      ),
    );
  }
}
