import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _controller = TextEditingController();
  String? _error;

  AppState get state => widget.state;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    final ok = state.addProject(_controller.text);
    setState(() {
      _error = ok || _controller.text.trim().isEmpty
          ? null
          : 'A project with that name already exists';
    });
    if (ok) _controller.clear();
  }

  void _remove(String id) {
    if (!state.removeProject(id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stop the timer before deleting this project.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => PageFrame(
        title: 'Projects',
        subtitle: 'What are you working on?',
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'New project',
                        prefixIcon: const Icon(Icons.create_new_folder_outlined),
                        errorText: _error,
                      ),
                      onSubmitted: (_) => _add(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: _add,
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (state.projects.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 56),
              child: Column(
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.primaryContainer,
                    ),
                    child: Icon(Icons.folder_open,
                        size: 44, color: scheme.onPrimaryContainer),
                  ),
                  const SizedBox(height: 16),
                  Text('No projects yet',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Add your first project above to start tracking.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else ...[
            SectionLabel('Your projects (${state.projects.length})'),
            for (var i = 0; i < state.projects.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FadeSlideIn(
                  index: i.clamp(0, 6),
                  child: Card(
                    child: ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      leading: ProjectAvatar(
                        name: state.projects[i].name,
                        color: projectColor(state.projects[i].name),
                      ),
                      title: Text(
                        state.projects[i].name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: IconButton(
                        tooltip: 'Delete project',
                        icon: Icon(Icons.delete_outline, color: scheme.error),
                        onPressed: () => _remove(state.projects[i].id),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
