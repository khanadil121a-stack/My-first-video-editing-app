import 'package:flutter/material.dart';
import 'models.dart';
import 'project_store.dart';
import 'scene_page.dart';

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

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<ProjectInfo> _projects = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final p = await listProjects();
      if (mounted) setState(() => _projects = p);
    } catch (_) {}
  }

  Future<void> _open(Ratio r) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ScenePage(initialRatio: r)),
    );
    _refresh();
  }

  Future<void> _openProject(ProjectInfo p) async {
    final data = await loadProject(p.name);
    if (!mounted) return;
    if (data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this scene')),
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
            if (_projects.isNotEmpty) ...[
              const Text(
                'My scenes',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              for (final p in _projects) _projectTile(p),
              const SizedBox(height: 16),
            ],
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
                  _RatioCard(ratio: r, onTap: () => _open(r)),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Coming soon: export to MP4.',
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
