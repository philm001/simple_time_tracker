enum RoundingMode {
  none('No rounding'),
  nearestTenth('Nearest 0.1 hour');

  const RoundingMode(this.label);
  final String label;

  String formatHoursValue(double hours) =>
      hours.toStringAsFixed(this == RoundingMode.none ? 2 : 1);

  String formatHours(Duration d) => formatHoursValue(hoursFor(d));

  double hoursFor(Duration d) {
    final hours = d.inMilliseconds / Duration.millisecondsPerHour;
    switch (this) {
      case RoundingMode.none:
        return hours;
      case RoundingMode.nearestTenth:
        return (hours * 10).round() / 10;
    }
  }
}

class Project {
  Project({required this.id, required this.name});

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory Project.fromJson(Map<String, dynamic> json) =>
      Project(id: json['id'] as String, name: json['name'] as String);
}

class TimedNote {
  TimedNote({required this.timestamp, required this.text});

  final DateTime timestamp;
  final String text;

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp.toIso8601String(),
        'text': text,
      };

  factory TimedNote.fromJson(Map<String, dynamic> json) => TimedNote(
        timestamp: DateTime.parse(json['timestamp'] as String),
        text: json['text'] as String,
      );
}

/// One cumulative entry per project per calendar day.
class TimeEntry {
  TimeEntry({
    required this.date,
    required this.projectId,
    required this.projectName,
    this.duration = Duration.zero,
    List<TimedNote>? notes,
  }) : notes = notes ?? [];

  /// Local calendar day, formatted yyyy-MM-dd.
  final String date;
  final String projectId;
  final String projectName;
  Duration duration;
  final List<TimedNote> notes;

  String get key => '$date|$projectId';

  Map<String, dynamic> toJson() => {
        'date': date,
        'projectId': projectId,
        'projectName': projectName,
        'millis': duration.inMilliseconds,
        'notes': notes.map((n) => n.toJson()).toList(),
      };

  factory TimeEntry.fromJson(Map<String, dynamic> json) => TimeEntry(
        date: json['date'] as String,
        projectId: json['projectId'] as String,
        projectName: json['projectName'] as String,
        duration: Duration(milliseconds: json['millis'] as int),
        notes: (json['notes'] as List)
            .map((n) => TimedNote.fromJson(n as Map<String, dynamic>))
            .toList(),
      );
}

class RunningSession {
  RunningSession({required this.projectId, required this.start});

  final String projectId;
  final DateTime start;

  Map<String, dynamic> toJson() =>
      {'projectId': projectId, 'start': start.toIso8601String()};

  factory RunningSession.fromJson(Map<String, dynamic> json) => RunningSession(
        projectId: json['projectId'] as String,
        start: DateTime.parse(json['start'] as String),
      );
}
