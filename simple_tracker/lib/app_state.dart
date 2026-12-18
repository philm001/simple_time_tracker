import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

final _dateFormat = DateFormat('yyyy-MM-dd');

String dateKey(DateTime d) => _dateFormat.format(d);

class AppState extends ChangeNotifier {
  AppState(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;

  static const _kProjects = 'projects';
  static const _kEntries = 'entries';
  static const _kRunning = 'running';
  static const _kSelected = 'selectedProject';
  static const _kTheme = 'themeMode';
  static const _kRounding = 'rounding';
  static const _kConfirmStop = 'confirmStop';
  static const _kUse24Hour = 'use24Hour';

  final List<Project> projects = [];
  final Map<String, TimeEntry> _entries = {};
  RunningSession? running;
  String? selectedProjectId;
  ThemeMode themeMode = ThemeMode.system;
  RoundingMode rounding = RoundingMode.none;
  bool confirmStop = true;
  bool use24Hour = false;

  void _load() {
    final projectsJson = _prefs.getString(_kProjects);
    if (projectsJson != null) {
      projects.addAll((jsonDecode(projectsJson) as List)
          .map((p) => Project.fromJson(p as Map<String, dynamic>)));
    }
    final entriesJson = _prefs.getString(_kEntries);
    if (entriesJson != null) {
      for (final e in (jsonDecode(entriesJson) as List)) {
        final entry = TimeEntry.fromJson(e as Map<String, dynamic>);
        _entries[entry.key] = entry;
      }
    }
    final runningJson = _prefs.getString(_kRunning);
    if (runningJson != null) {
      running = RunningSession.fromJson(
          jsonDecode(runningJson) as Map<String, dynamic>);
    }
    selectedProjectId = _prefs.getString(_kSelected);
    if (!projects.any((p) => p.id == selectedProjectId)) {
      selectedProjectId = null;
    }
    themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == _prefs.getString(_kTheme),
      orElse: () => ThemeMode.system,
    );
    rounding = RoundingMode.values.firstWhere(
      (m) => m.name == _prefs.getString(_kRounding),
      orElse: () => RoundingMode.none,
    );
    confirmStop = _prefs.getBool(_kConfirmStop) ?? true;
    use24Hour = _prefs.getBool(_kUse24Hour) ?? false;
  }

  Future<void> _saveProjects() => _prefs.setString(
      _kProjects, jsonEncode(projects.map((p) => p.toJson()).toList()));

  Future<void> _saveEntries() => _prefs.setString(
      _kEntries, jsonEncode(_entries.values.map((e) => e.toJson()).toList()));

  Future<void> _saveRunning() => running == null
      ? _prefs.remove(_kRunning)
      : _prefs.setString(_kRunning, jsonEncode(running!.toJson()));

  // Projects

  Project? projectById(String? id) {
    for (final p in projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Returns false if the name is empty or already exists.
  bool addProject(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    final exists =
        projects.any((p) => p.name.toLowerCase() == trimmed.toLowerCase());
    if (exists) return false;
    final project = Project(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: trimmed,
    );
    projects.add(project);
    selectedProjectId ??= project.id;
    _saveProjects();
    _prefs.setString(_kSelected, selectedProjectId!);
    notifyListeners();
    return true;
  }

  /// Returns false if the project is currently being timed.
  bool removeProject(String id) {
    if (running?.projectId == id) return false;
    projects.removeWhere((p) => p.id == id);
    if (selectedProjectId == id) {
      selectedProjectId = projects.isEmpty ? null : projects.first.id;
      if (selectedProjectId == null) {
        _prefs.remove(_kSelected);
      } else {
        _prefs.setString(_kSelected, selectedProjectId!);
      }
    }
    _saveProjects();
    notifyListeners();
    return true;
  }

  void selectProject(String? id) {
    if (running != null || id == null) return;
    selectedProjectId = id;
    _prefs.setString(_kSelected, id);
    notifyListeners();
  }

  // Tracking

  void start() {
    final id = selectedProjectId;
    if (running != null || id == null) return;
    running = RunningSession(projectId: id, start: DateTime.now());
    _saveRunning();
    notifyListeners();
  }

  /// Stops the timer, adding time (split across midnight) and an optional note.
  void stop({String note = ''}) {
    final session = running;
    if (session == null) return;
    final end = DateTime.now();
    final name = projectById(session.projectId)?.name ?? 'Unknown project';

    late TimeEntry entry;
    for (final (day, d) in _sessionSegments(session, end)) {
      entry = _addTime(session.projectId, name, day, d);
    }
    final trimmed = note.trim();
    if (trimmed.isNotEmpty) {
      entry.notes.add(TimedNote(timestamp: end, text: trimmed));
    }

    running = null;
    _saveRunning();
    _saveEntries();
    notifyListeners();
  }

  TimeEntry _addTime(String projectId, String name, DateTime day, Duration d) {
    final key = '${dateKey(day)}|$projectId';
    final entry = _entries.putIfAbsent(
      key,
      () => TimeEntry(
          date: dateKey(day), projectId: projectId, projectName: name),
    );
    entry.duration += d;
    return entry;
  }

  // Reporting

  List<TimeEntry> get allEntries {
    final list = _entries.values.toList()
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        return byDate != 0
            ? byDate
            : a.projectName.toLowerCase().compareTo(b.projectName.toLowerCase());
      });
    return list;
  }

  /// Splits a session at midnight; always returns at least one segment.
  List<(DateTime, Duration)> _sessionSegments(RunningSession session, DateTime end) {
    final out = <(DateTime, Duration)>[];
    var cursor = session.start;
    while (cursor.isBefore(end) && dateKey(cursor) != dateKey(end)) {
      final midnight = DateTime(cursor.year, cursor.month, cursor.day + 1);
      out.add((cursor, midnight.difference(cursor)));
      cursor = midnight;
    }
    out.add((cursor, end.isAfter(cursor) ? end.difference(cursor) : Duration.zero));
    return out;
  }

  Iterable<(DateTime, Duration)> _liveSegments(DateTime now) {
    final session = running;
    return session == null ? const [] : _sessionSegments(session, now);
  }

  /// Per-project totals (keyed by name) for one day, including the live session.
  Map<String, Duration> projectTotalsFor(DateTime day, DateTime now) {
    final key = dateKey(day);
    final result = <String, Duration>{};
    for (final e in _entries.values.where((e) => e.date == key)) {
      result[e.projectName] = (result[e.projectName] ?? Duration.zero) + e.duration;
    }
    final name = projectById(running?.projectId)?.name ?? 'Unknown project';
    for (final (d, dur) in _liveSegments(now)) {
      if (dateKey(d) == key) {
        result[name] = (result[name] ?? Duration.zero) + dur;
      }
    }
    return result;
  }

  /// Per-project totals for each day-of-month, including the live session.
  Map<int, Map<String, Duration>> monthTotals(DateTime month, DateTime now) {
    final prefix = dateKey(DateTime(month.year, month.month)).substring(0, 7);
    final result = <int, Map<String, Duration>>{};
    void add(String date, String name, Duration d) {
      if (!date.startsWith(prefix)) return;
      final day = result.putIfAbsent(int.parse(date.substring(8)), () => {});
      day[name] = (day[name] ?? Duration.zero) + d;
    }
    for (final e in _entries.values) {
      add(e.date, e.projectName, e.duration);
    }
    final liveName = projectById(running?.projectId)?.name ?? 'Unknown project';
    for (final (d, dur) in _liveSegments(now)) {
      add(dateKey(d), liveName, dur);
    }
    return result;
  }

  /// Today's per-project totals, including the live session.
  Map<String, Duration> todayByProject(DateTime now) =>
      projectTotalsFor(now, now);

  /// Notes for a project on a day, oldest first.
  List<TimedNote> notesFor(DateTime day, String projectName) {
    final key = dateKey(day);
    final notes = [
      for (final e in _entries.values)
        if (e.date == key && e.projectName == projectName) ...e.notes,
    ]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return notes;
  }

  DateFormat get timeFormat => use24Hour ? DateFormat('HH:mm') : DateFormat('h:mm a');

  bool get hasEntries => _entries.isNotEmpty;

  // Settings

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    _prefs.setString(_kTheme, mode.name);
    notifyListeners();
  }

  void setRounding(RoundingMode mode) {
    rounding = mode;
    _prefs.setString(_kRounding, mode.name);
    notifyListeners();
  }

  void setUse24Hour(bool value) {
    use24Hour = value;
    _prefs.setBool(_kUse24Hour, value);
    notifyListeners();
  }

  void setConfirmStop(bool value) {
    confirmStop = value;
    _prefs.setBool(_kConfirmStop, value);
    notifyListeners();
  }

  Future<void> deleteAllEntries() async {
    _entries.clear();
    running = null;
    await _saveEntries();
    await _saveRunning();
    notifyListeners();
  }
}
