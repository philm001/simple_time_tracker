import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../csv_exporter.dart';
import '../models.dart';
import '../widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.state});

  final AppState state;

  bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  Future<void> _export(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    final csv = buildCsv(state.allEntries, state.rounding);
    final fileName =
        'time_entries_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv';
    try {
      if (_isDesktop) {
        final location = await getSaveLocation(
          suggestedName: fileName,
          acceptedTypeGroups: const [
            XTypeGroup(label: 'CSV', extensions: ['csv']),
          ],
        );
        if (location == null) return;
        await File(location.path).writeAsString(csv);
        messenger.showSnackBar(SnackBar(content: Text('Saved to ${location.path}')));
      } else {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}${Platform.pathSeparator}$fileName');
        await file.writeAsString(csv);
        await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          subject: 'Time entries',
          sharePositionOrigin: origin,
        ));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: Icon(Icons.warning_amber_rounded,
            size: 36, color: Theme.of(context).colorScheme.error),
        title: const Text('Delete all time entries?'),
        content: const Text(
            'This permanently removes all recorded time and notes, including any running timer. Projects are kept. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await state.deleteAllEntries();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('All time entries deleted')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => PageFrame(
        title: 'Settings',
        subtitle: 'Make it yours',
        children: [
          FadeSlideIn(
            child: _Group(
              icon: Icons.palette_outlined,
              title: 'Appearance',
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto),
                            label: Text('System')),
                        ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode),
                            label: Text('Light')),
                        ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode),
                            label: Text('Dark')),
                      ],
                      selected: {state.themeMode},
                      onSelectionChanged: (s) => state.setThemeMode(s.first),
                    ),
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 1,
            child: _Group(
              icon: Icons.timer_outlined,
              title: 'Timer',
              children: [
                SwitchListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  title: const Text('Confirm before stopping'),
                  subtitle: const Text('Ask for confirmation when you tap Stop'),
                  value: state.confirmStop,
                  onChanged: state.setConfirmStop,
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 2,
            child: _Group(
              icon: Icons.timelapse,
              title: 'Time rounding',
              children: [
                RadioGroup<RoundingMode>(
                  groupValue: state.rounding,
                  onChanged: (m) {
                    if (m != null) state.setRounding(m);
                  },
                  child: Column(
                    children: [
                      for (final mode in RoundingMode.values)
                        RadioListTile<RoundingMode>(
                          title: Text(mode.label),
                          subtitle: mode == RoundingMode.nearestTenth
                              ? const Text("Applied to each project's daily total")
                              : null,
                          value: mode,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 3,
            child: _Group(
              icon: Icons.storage_outlined,
              title: 'Data',
              children: [
                Builder(
                  builder: (context) => ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    leading: Icon(Icons.file_download_outlined,
                        color: state.hasEntries ? scheme.primary : null),
                    title: const Text('Export as CSV'),
                    subtitle: Text(_isDesktop
                        ? 'Save a CSV file to your computer'
                        : 'Share the CSV via email, messages, and more'),
                    trailing: const Icon(Icons.chevron_right),
                    enabled: state.hasEntries,
                    onTap: () => _export(context),
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 4,
            child: Card(
              color: scheme.errorContainer.withValues(alpha: 0.4),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.shield_outlined, color: scheme.error),
                        const SizedBox(width: 8),
                        Text('Danger zone',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                    color: scheme.error,
                                    fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Permanently remove all recorded time and notes from this device.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.error,
                          foregroundColor: scheme.onError,
                        ),
                        onPressed: () => _confirmDelete(context),
                        icon: const Icon(Icons.delete_forever),
                        label: const Text('Delete all time entries'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.icon, required this.title, required this.children});

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(title, icon: icon),
          Card(child: Column(children: children)),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
