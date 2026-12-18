import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'app_state.dart';
import 'csv_exporter.dart';
import 'theme.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

Duration _sum(Iterable<Duration> ds) => ds.fold(Duration.zero, (a, b) => a + b);

/// Month grid of daily totals; tapping a day shows its per-project bar graph.
class CalendarSection extends StatefulWidget {
  const CalendarSection({super.key, required this.state, required this.now});

  final AppState state;
  final DateTime now;

  @override
  State<CalendarSection> createState() => _CalendarSectionState();
}

class _CalendarSectionState extends State<CalendarSection> {
  late DateTime _month = DateTime(widget.now.year, widget.now.month);
  DateTime? _selected;

  AppState get state => widget.state;
  DateTime get now => widget.now;

  bool get _canGoNextMonth =>
      _month.isBefore(DateTime(now.year, now.month));

  void _shiftMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  void _shiftDay(int delta) => setState(() {
        final s = _selected!;
        _selected = DateTime(s.year, s.month, s.day + delta);
      });

  void _backToMonth() => setState(() {
        _month = DateTime(_selected!.year, _selected!.month);
        _selected = null;
      });

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, ?current],
            ),
            child: selected == null
                ? _buildMonth(context)
                : _buildDay(context, selected),
          ),
        ),
      ),
    );
  }

  Widget _buildMonth(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = MaterialLocalizations.of(context);
    final totals = state.monthTotals(_month, now);
    final monthDurations = totals.values.expand((m) => m.values);
    final monthRaw = _sum(monthDurations);
    final maxMs = totals.values.fold(0, (a, m) {
      final ms = _sum(m.values).inMilliseconds;
      return ms > a ? ms : a;
    });

    final firstDow = l10n.firstDayOfWeekIndex; // 0 = Sunday
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leading =
        (DateTime(_month.year, _month.month, 1).weekday % 7 - firstDow + 7) % 7;
    final rows = ((leading + daysInMonth) / 7).ceil();
    final today = _dateOnly(now);

    return Column(
      key: ValueKey('month-${_month.year}-${_month.month}'),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _shiftMonth(-1),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    DateFormat('MMMM yyyy').format(_month),
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    monthRaw == Duration.zero
                        ? 'Nothing tracked'
                        : '${formatTotal(monthDurations, state.rounding)} this month',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              icon: const Icon(Icons.chevron_right),
              onPressed: _canGoNextMonth ? () => _shiftMonth(1) : null,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    l10n.narrowWeekdays[(firstDow + i) % 7],
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: _dayCell(
                    context,
                    r * 7 + c - leading + 1,
                    daysInMonth,
                    totals,
                    maxMs,
                    today,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _dayCell(
    BuildContext context,
    int day,
    int daysInMonth,
    Map<int, Map<String, Duration>> totals,
    int maxMs,
    DateTime today,
  ) {
    if (day < 1 || day > daysInMonth) {
      return const AspectRatio(aspectRatio: 0.8, child: SizedBox.shrink());
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final date = DateTime(_month.year, _month.month, day);
    final perProject = totals[day]?.values ?? const <Duration>[];
    final total = _sum(perProject);
    final isToday = date == today;
    final intensity = maxMs == 0 ? 0.0 : total.inMilliseconds / maxMs;
    final label =
        total.inSeconds == 0 ? '' : formatTotal(perProject, state.rounding);

    return AspectRatio(
      aspectRatio: 0.8,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: total == Duration.zero
              ? Colors.transparent
              : scheme.primary.withValues(alpha: 0.12 + 0.38 * intensity),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: isToday
                ? BorderSide(color: scheme.primary, width: 2)
                : BorderSide.none,
          ),
          child: InkWell(
            customBorder: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () => setState(() => _selected = date),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$day',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  if (label.isNotEmpty)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDay(BuildContext context, DateTime day) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final totals = state.projectTotalsFor(day, now);
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final dayTotal = _sum(totals.values);
    final maxMs = sorted.isEmpty ? 0 : sorted.first.value.inMilliseconds;
    final isFutureNext = !day.isBefore(_dateOnly(now));

    return Column(
      key: ValueKey('day-${day.year}-${day.month}-${day.day}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back to month',
              icon: const Icon(Icons.arrow_back),
              onPressed: _backToMonth,
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    DateFormat('EEEE, MMM d').format(day),
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    dayTotal == Duration.zero
                        ? 'Nothing tracked'
                        : '${formatTotal(totals.values, state.rounding)} total',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Previous day',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _shiftDay(-1),
            ),
            IconButton(
              tooltip: 'Next day',
              icon: const Icon(Icons.chevron_right),
              onPressed: isFutureNext ? null : () => _shiftDay(1),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (sorted.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.bar_chart, size: 40, color: scheme.outline),
                  const SizedBox(height: 8),
                  Text('No time tracked on this day',
                      style: TextStyle(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          )
        else
          for (final e in sorted)
            _BarRow(
              name: e.key,
              duration: e.value,
              fraction: maxMs == 0 ? 0 : e.value.inMilliseconds / maxMs,
              hoursText: state.rounding.formatHours(e.value),
            ),
      ],
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.name,
    required this.duration,
    required this.fraction,
    required this.hoursText,
  });

  final String name;
  final Duration duration;
  final double fraction;
  final String hoursText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = projectColor(name);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${formatDuration(duration)}  \u00b7  $hoursText h',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            height: 18,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.centerLeft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraction),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                widthFactor: v.clamp(0.02, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    gradient: LinearGradient(
                      colors: [color.withValues(alpha: 0.7), color],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
