import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simple_tracker/app_state.dart';
import 'package:simple_tracker/csv_exporter.dart';
import 'package:simple_tracker/main.dart';
import 'package:simple_tracker/models.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('time for the same project is combined, notes kept separately', () async {
    final state = AppState(await SharedPreferences.getInstance());
    state.addProject('Alpha');
    state.start();
    state.stop(note: 'first');
    state.start();
    state.stop(note: 'second');

    expect(state.allEntries, hasLength(1));
    expect(state.allEntries.single.notes.map((n) => n.text), ['first', 'second']);
  });

  test('rounding to nearest tenth of an hour', () {
    expect(RoundingMode.nearestTenth.hoursFor(const Duration(minutes: 10)), 0.2);
    expect(RoundingMode.nearestTenth.hoursFor(const Duration(minutes: 2)), 0.0);
    expect(RoundingMode.none.hoursFor(const Duration(minutes: 30)), 0.5);
  });

  test('csv escapes commas and quotes', () {
    final entry = TimeEntry(
      date: '2026-01-01',
      projectId: '1',
      projectName: 'A, "B"',
      duration: const Duration(hours: 1),
    );
    expect(buildCsv([entry], RoundingMode.none), contains('"A, ""B"""'));
  });

  test('day and month totals include tracked projects', () async {
    final state = AppState(await SharedPreferences.getInstance());
    state.addProject('Alpha');
    state.start();
    state.stop();
    final now = DateTime.now();

    expect(state.projectTotalsFor(now, now).keys, ['Alpha']);
    expect(state.monthTotals(now, now).keys, contains(now.day));
    expect(state.projectTotalsFor(now.subtract(const Duration(days: 40)), now), isEmpty);
  });

  testWidgets('tapping a calendar day opens the day view', (tester) async {
    final state = AppState(await SharedPreferences.getInstance());
    state.addProject('Alpha');
    state.start();
    state.stop();
    await tester.pumpWidget(TimeTrackerApp(state: state));

    final today = find.text('${DateTime.now().day}');
    await tester.scrollUntilVisible(today, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(today);
    await tester.pumpAndSettle();
    await tester.tap(today);
    await tester.pumpAndSettle();

    expect(find.byTooltip('Back to month'), findsOneWidget);
  });

  testWidgets('tapping a project row reveals its timestamped notes', (tester) async {
    final state = AppState(await SharedPreferences.getInstance());
    state.addProject('Alpha');
    state.start();
    state.stop(note: 'wrote the report');
    await tester.pumpWidget(TimeTrackerApp(state: state));

    expect(find.text('wrote the report'), findsNothing);
    await tester.scrollUntilVisible(find.byIcon(Icons.expand_more), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(ListView).first, const Offset(0, 150));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pumpAndSettle();
    expect(find.text('wrote the report'), findsOneWidget);
  });

  testWidgets('shows the three tabs', (tester) async {
    final state = AppState(await SharedPreferences.getInstance());
    await tester.pumpWidget(TimeTrackerApp(state: state));
    expect(find.text('Track'), findsOneWidget);
    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
}
