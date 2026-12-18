import 'package:intl/intl.dart';

import 'models.dart';

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

/// Same format as the Today's total card: h:mm:ss, or summed rounded hours when rounding is on.
String formatTotal(Iterable<Duration> perProject, RoundingMode rounding) {
  if (rounding == RoundingMode.none) {
    return formatDuration(perProject.fold(Duration.zero, (a, b) => a + b));
  }
  final hours = perProject.fold<double>(0, (a, d) => a + rounding.hoursFor(d));
  return '${rounding.formatHoursValue(hours)} h';
}

String _escape(String v) {
  if (v.contains(RegExp(r'[",\r\n]'))) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

String buildCsv(List<TimeEntry> entries, RoundingMode rounding,
    {bool use24Hour = true}) {
  final stamp = DateFormat(use24Hour ? 'yyyy-MM-dd HH:mm' : 'yyyy-MM-dd h:mm a');
  final rows = <List<String>>[
    ['Date', 'Project', 'Duration (h:mm:ss)', 'Hours (${rounding.label})', 'Notes'],
    for (final e in entries)
      [
        e.date,
        e.projectName,
        formatDuration(e.duration),
        rounding.formatHours(e.duration),
        e.notes.map((n) => '[${stamp.format(n.timestamp)}] ${n.text}').join('\n'),
      ],
  ];
  return rows.map((r) => r.map(_escape).join(',')).join('\r\n');
}
