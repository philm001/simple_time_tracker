import 'package:intl/intl.dart';

import 'models.dart';

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

String _escape(String v) {
  if (v.contains(RegExp(r'[",\r\n]'))) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

String buildCsv(List<TimeEntry> entries, RoundingMode rounding) {
  final stamp = DateFormat('yyyy-MM-dd HH:mm');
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
