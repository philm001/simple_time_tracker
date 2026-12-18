import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../adaptive.dart';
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
      showMessage(
        context,
        'Stop the timer before deleting this project.',
        type: AdaptiveSnackBarType.warning,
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AdaptiveTextField(
                          controller: _controller,
                          placeholder: 'New project',
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          prefixIcon: const Icon(Icons.create_new_folder_outlined),
                          decoration: const InputDecoration(
                            labelText: 'New project',
                            prefixIcon: Icon(Icons.create_new_folder_outlined),
                          ),
                          onSubmitted: (_) => _add(),
                        ),
                      ),
                      const SizedBox(width: 12),
                      AdaptiveButton(
                        onPressed: _add,
                        label: 'Add',
                        size: AdaptiveButtonSize.large,
                      ),
                    ],
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, left: 4),
                      child: Text(_error!, style: TextStyle(color: scheme.error)),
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
                    clipBehavior: Clip.antiAlias,
                    child: AdaptiveListTile(
                      backgroundColor: Colors.transparent,
                      hideBottomDivider: true,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: ProjectAvatar(
                        name: state.projects[i].name,
                        color: projectColor(state.projects[i].name),
                      ),
                      title: Text(
                        state.projects[i].name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: AdaptiveButton.icon(
                        icon: Icons.delete_outline,
                        iconColor: scheme.error,
                        style: AdaptiveButtonStyle.plain,
                        size: AdaptiveButtonSize.small,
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
