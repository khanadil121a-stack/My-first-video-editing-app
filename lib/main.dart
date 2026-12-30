import 'package:flutter/material.dart';
import 'character_library.dart';
import 'character_store.dart';
import 'models.dart';
import 'project_store.dart';
import 'scene_page.dart';

void main() => runApp(const SceneApp());

class SceneApp extends StatelessWidget {
  const SceneApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Animora',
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

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<ProjectInfo> _projects = [];
  int _charCount = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final p = await listProjects();
      final c = await listCharacters();
      if (mounted) {
        setState(() {
          _projects = p;
          _charCount = c.length;
        });
      }
    } catch (_) {}
  }

  Future<void> _create() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScenePage(initialRatio: ratios[0]),
      ),
    );
    _refresh();
  }

  Future<void> _openLibrary() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CharacterLibraryPage()),
    );
    _refresh();
  }

  Future<void> _openProject(ProjectInfo p) async {
    final data = await loadProject(p.name);
    if (!mounted) return;
    if (data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this draft')),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScenePage(
          initialRatio: ratios[data.ratioIndex],
          projectName: p.name,
          data: data,
        ),
      ),
    );
    _refresh();
  }

  Future<void> _delete(ProjectInfo p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${p.name}"?'),
        content: const Text('This cannot be undone.'),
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
    await deleteProject(p.name);
    _refresh();
  }

  String _fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';

  Widget _createBox(ColorScheme cs) {
    return InkWell(
      onTap: _create,
      borderRadius: BorderRadius.circular(24),
      child: Ink(
        height: 180,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: [cs.primary, cs.tertiary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: Colors.white,
              child: Icon(Icons.add, size: 40, color: cs.primary),
            ),
            const SizedBox(height: 14),
            const Text(
              'Create video',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Start a new animated scene',
              style: TextStyle(fontSize: 13, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _libraryCard() {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.people_alt_outlined),
        title: const Text('My characters'),
        subtitle: Text('$_charCount in your library'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _openLibrary,
      ),
    );
  }

  Widget _projectTile(ProjectInfo p) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.movie_outlined),
        title: Text(p.name),
        subtitle: Text('Saved ${_fmt(p.modified)}'),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Delete',
          onPressed: () => _delete(p),
        ),
        onTap: () => _openProject(p),
      ),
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
            const SizedBox(height: 8),
            const Text(
              'Animora',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _createBox(cs),
            const SizedBox(height: 14),
            _libraryCard(),
            const SizedBox(height: 28),
            Row(
              children: [
                const Text(
                  'Drafts',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${_projects.length})',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_projects.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  'No drafts yet. Your videos are saved here automatically, so you can continue them any time.',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              )
            else
              for (final p in _projects) _projectTile(p),
          ],
        ),
      ),
    );
  }
}
