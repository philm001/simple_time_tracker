import 'dart:async';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../adaptive.dart';
import '../app_state.dart';
import '../calendar_section.dart';
import '../csv_exporter.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key, required this.state});

  final AppState state;

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  final _noteController = TextEditingController();
  Timer? _ticker;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.running != null && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final session = state.running;
    if (session == null) {
      state.start();
      return;
    }
    if (state.confirmStop) {
      final name = state.projectById(session.projectId)?.name ?? 'Unknown project';
      final elapsed = DateTime.now().difference(session.start);
      final confirmed = await showConfirmDialog(
        context,
        title: 'Stop this session?',
        message: '$name · ${formatDuration(elapsed)} will be added to today\'s total.',
        confirmLabel: 'Stop',
        cancelLabel: 'Keep tracking',
        sfSymbol: 'stop.circle',
        icon: Icons.stop_circle_outlined,
      );
      if (!confirmed || !mounted) return;
    }
    state.stop(note: _noteController.text);
    _noteController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final now = DateTime.now();
        final scheme = Theme.of(context).colorScheme;
        final session = state.running;
        final isRunning = session != null;
        final byProject = state.todayByProject(now);
        final total = byProject.values.fold(Duration.zero, (a, b) => a + b);
        final selected = state.projectById(state.selectedProjectId);

        return PageFrame(
          title: 'Today',
          subtitle: DateFormat('EEEE, MMMM d').format(now),
          children: [
            FadeSlideIn(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _RecordButton(
                        running: isRunning,
                        onPressed: selected == null ? null : _toggle,
                      ),
                      Flexible(
                        child: _Stopwatch(
                          elapsed: isRunning
                              ? now.difference(session.start)
                              : Duration.zero,
                          active: isRunning,
                          blink: now.second.isEven,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    isRunning ? 'Tap to stop and save' : 'Tap to start',
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SectionLabel('Session', icon: Icons.work_outline),
            FadeSlideIn(
              index: 1,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      if (state.projects.isEmpty)
                        Row(
                          children: [
                            Icon(Icons.info_outline, color: scheme.primary),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                  'Add a project in the Projects tab to start tracking.'),
                            ),
                          ],
                        )
                      else if (PlatformInfo.isIOS)
                        _IosProjectPicker(
                          state: state,
                          locked: isRunning,
                        )
                      else
                        DropdownButtonFormField<String>(
                          key: ValueKey('${state.selectedProjectId}-$isRunning'),
                          initialValue: state.selectedProjectId,
                          isExpanded: true,
                          borderRadius: BorderRadius.circular(16),
                          decoration: const InputDecoration(
                            labelText: 'Project',
                            prefixIcon: Icon(Icons.folder_outlined),
                          ),
                          items: [
                            for (final p in state.projects)
                              DropdownMenuItem(
                                value: p.id,
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                        radius: 6,
                                        backgroundColor: projectColor(p.name)),
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Text(p.name,
                                          overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          onChanged: isRunning ? null : state.selectProject,
                        ),
                      const SizedBox(height: 16),
                      AdaptiveTextField(
                        controller: _noteController,
                        placeholder: 'Notes (optional)',
                        prefixIcon: const Icon(Icons.edit_note),
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          prefixIcon: Icon(Icons.edit_note),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Saved with a timestamp when you stop',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            FadeSlideIn(
              index: 2,
              child: _TotalCard(
                total: total,
                roundedHours: state.rounding == RoundingMode.none
                    ? null
                    : byProject.values
                        .fold<double>(0, (a, d) => a + state.rounding.hoursFor(d)),
                rounding: state.rounding,
              ),
            ),
            if (byProject.isNotEmpty) ...[
              const SectionLabel('Today by project', icon: Icons.pie_chart_outline),
              FadeSlideIn(
                index: 3,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        for (final e in byProject.entries)
                          _ProjectRow(
                            key: ValueKey(e.key),
                            name: e.key,
                            duration: e.value,
                            share: total.inMilliseconds == 0
                                ? 0
                                : e.value.inMilliseconds / total.inMilliseconds,
                            hoursText: state.rounding.formatHours(e.value),
                            notes: state.notesFor(now, e.key),
                            timeFormat: state.timeFormat,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SectionLabel('Calendar', icon: Icons.calendar_month_outlined),
            FadeSlideIn(
              key: const ValueKey('calendar'),
              index: 5,
              child: CalendarSection(state: state, now: now),
            ),
          ],
        );
      },
    );
  }
}

class _IosProjectPicker extends StatelessWidget {
  const _IosProjectPicker({required this.state, required this.locked});

  final AppState state;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = state.projectById(state.selectedProjectId);
    final field = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 6,
            backgroundColor: projectColor(selected?.name ?? ''),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(selected?.name ?? 'Select a project',
                overflow: TextOverflow.ellipsis),
          ),
          if (!locked) Icon(Icons.unfold_more, color: scheme.onSurfaceVariant),
        ],
      ),
    );
    if (locked) return Opacity(opacity: 0.6, child: field);
    return AdaptivePopupMenuButton.widget<String>(
      items: [
        for (final p in state.projects)
          AdaptivePopupMenuItem<String>(
            label: p.name,
            value: p.id,
            selected: p.id == state.selectedProjectId,
          ),
      ],
      onSelected: (index, item) => state.selectProject(item.value),
      child: field,
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({
    required this.total,
    required this.roundedHours,
    required this.rounding,
  });

  final Duration total;
  final double? roundedHours;
  final RoundingMode rounding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = scheme.onPrimary;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, scheme.tertiary],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.35),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule, size: 18, color: fg.withValues(alpha: 0.85)),
              const SizedBox(width: 8),
              Text(
                "Today's total",
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: fg.withValues(alpha: 0.85)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: roundedHours == null
                    ? formatDuration(total)
                    : rounding.formatHoursValue(roundedHours!),
                children: [
                  if (roundedHours != null)
                    TextSpan(
                      text: ' h',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: fg.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w400,
                          ),
                    ),
                ],
              ),
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: fg,
                fontWeight: FontWeight.w300,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stopwatch extends StatelessWidget {
  const _Stopwatch({
    required this.elapsed,
    required this.active,
    required this.blink,
  });

  final Duration elapsed;
  final bool active;
  final bool blink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedOpacity(
                opacity: active ? (blink ? 1 : 0.25) : 0.3,
                duration: const Duration(milliseconds: 500),
                child: CircleAvatar(
                  radius: 4,
                  backgroundColor:
                      active ? scheme.error : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'SESSION',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatDuration(elapsed),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: active ? null : scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectRow extends StatefulWidget {
  const _ProjectRow({
    super.key,
    required this.name,
    required this.duration,
    required this.share,
    required this.hoursText,
    required this.notes,
    required this.timeFormat,
  });

  final String name;
  final Duration duration;
  final double share;
  final String hoursText;
  final List<TimedNote> notes;
  final DateFormat timeFormat;

  @override
  State<_ProjectRow> createState() => _ProjectRowState();
}

class _ProjectRowState extends State<_ProjectRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = projectColor(widget.name);
    final hasNotes = widget.notes.isNotEmpty;
    final expanded = _expanded && hasNotes;

    return Column(
      children: [
        InkWell(
          onTap: hasNotes ? () => setState(() => _expanded = !_expanded) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                ProjectAvatar(name: widget.name, color: color),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(widget.name,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600)),
                          ),
                          if (hasNotes) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.sticky_note_2_outlined,
                                size: 14, color: scheme.onSurfaceVariant),
                            const SizedBox(width: 2),
                            Text('${widget.notes.length}',
                                style: theme.textTheme.labelSmall
                                    ?.copyWith(color: scheme.onSurfaceVariant)),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: widget.share),
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => LinearProgressIndicator(
                            value: v,
                            minHeight: 6,
                            color: color,
                            backgroundColor: color.withValues(alpha: 0.15),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatDuration(widget.duration),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '${widget.hoursText} h',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
                if (hasNotes)
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.expand_more, color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(70, 0, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final n in widget.notes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  widget.timeFormat.format(n.timestamp),
                                  style: TextStyle(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text(n.text)),
                            ],
                          ),
                        ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _RecordButton extends StatefulWidget {
  const _RecordButton({required this.running, required this.onPressed});

  final bool running;
  final VoidCallback? onPressed;

  @override
  State<_RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<_RecordButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.running) _pulse.repeat();
  }

  @override
  void didUpdateWidget(_RecordButton old) {
    super.didUpdateWidget(old);
    if (widget.running && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!widget.running && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    final running = widget.running;
    final color = !enabled
        ? scheme.surfaceContainerHighest
        : running
            ? scheme.error
            : scheme.primary;
    final fg = !enabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : running
            ? scheme.onError
            : scheme.onPrimary;

    return Semantics(
      button: true,
      label: running ? 'Stop timer' : 'Start timer',
      child: SizedBox(
        width: 150,
        height: 150,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (running)
              AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) {
                  final t = _pulse.value;
                  return Container(
                    width: 96 + 54 * t,
                    height: 96 + 54 * t,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.error.withValues(alpha: 0.28 * (1 - t)),
                    ),
                  );
                },
              ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                boxShadow: enabled
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.45),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ]
                    : null,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.onPressed,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        running ? Icons.stop_rounded : Icons.play_arrow_rounded,
                        key: ValueKey(running),
                        size: 52,
                        color: fg,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
