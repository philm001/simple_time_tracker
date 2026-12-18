import 'dart:convert';
import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../adaptive.dart';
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
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    final csv = buildCsv(state.allEntries, state.rounding,
        use24Hour: state.use24Hour);
    final now = DateTime.now();
    final fileName = 'time_entries_${DateFormat('yyyyMMdd_HHmm').format(now)}.csv';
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
        if (context.mounted) {
          showMessage(context, 'Saved to ${location.path}',
              type: AdaptiveSnackBarType.success);
        }
        return;
      }
      try {
        await FlutterEmailSender.send(Email(
          subject: 'Time entries',
          body: 'Time entries exported ${DateFormat.yMMMd().format(now)}.',
          attachments: [
            EmailAttachment.data(
              utf8.encode(csv),
              fileName: fileName,
              mimeType: 'text/csv',
            ),
          ],
        ));
      } on FlutterEmailSenderNotAvailableException {
        await _shareFile(csv, fileName, origin);
      } on FlutterEmailSenderUnsupportedFeatureException {
        await _shareFile(csv, fileName, origin);
      }
    } catch (e) {
      if (context.mounted) {
        showMessage(context, 'Share failed: $e', type: AdaptiveSnackBarType.error);
      }
    }
  }

  /// Fallback when no mail composer with attachment support is available.
  Future<void> _shareFile(String csv, String fileName, Rect? origin) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsString(csv);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'text/csv')],
      subject: 'Time entries',
      sharePositionOrigin: origin,
    ));
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete all time entries?',
      message:
          'This permanently removes all recorded time and notes, including any running timer. Projects are kept. This cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (!confirmed) return;
    await state.deleteAllEntries();
    if (context.mounted) {
      showMessage(context, 'All time entries deleted',
          type: AdaptiveSnackBarType.success);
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
                  child: AdaptiveChoice<ThemeMode>(
                    options: const {
                      ThemeMode.system: 'System',
                      ThemeMode.light: 'Light',
                      ThemeMode.dark: 'Dark',
                    },
                    value: state.themeMode,
                    onChanged: state.setThemeMode,
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Time format',
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 12),
                      AdaptiveChoice<bool>(
                        options: const {false: '12-hour', true: '24-hour'},
                        value: state.use24Hour,
                        onChanged: state.setUse24Hour,
                      ),
                    ],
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
                AdaptiveListTile(
                  backgroundColor: Colors.transparent,
                  hideBottomDivider: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  title: const Text('Confirm before stopping'),
                  subtitle: const Text('Ask for confirmation when you tap Stop'),
                  trailing: AdaptiveSwitch(
                    value: state.confirmStop,
                    onChanged: state.setConfirmStop,
                  ),
                  onTap: () => state.setConfirmStop(!state.confirmStop),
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
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AdaptiveChoice<RoundingMode>(
                        options: {
                          for (final m in RoundingMode.values) m: m.label,
                        },
                        value: state.rounding,
                        onChanged: state.setRounding,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "Rounding is applied to each project's daily total.",
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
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
                  builder: (context) => AdaptiveListTile(
                    backgroundColor: Colors.transparent,
                    hideBottomDivider: true,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    leading: Icon(
                        _isDesktop
                            ? Icons.file_download_outlined
                            : Icons.share_outlined,
                        color: state.hasEntries ? scheme.primary : null),
                    title: Text(_isDesktop ? 'Export as CSV' : 'Share'),
                    subtitle: Text(_isDesktop
                        ? 'Save a CSV file to your computer'
                        : 'Email the CSV from your default mail app'),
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
                      child: AdaptiveButton(
                        color: scheme.error,
                        textColor: scheme.onError,
                        size: AdaptiveButtonSize.large,
                        onPressed: () => _confirmDelete(context),
                        label: 'Delete all time entries',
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
