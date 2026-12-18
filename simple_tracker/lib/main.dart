import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adaptive.dart';
import 'app_state.dart';
import 'screens/projects_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/track_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(TimeTrackerApp(state: AppState(prefs)));
}

class TimeTrackerApp extends StatelessWidget {
  const TimeTrackerApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => AdaptiveApp(
        title: 'Simple Time Tracker',
        themeMode: state.themeMode,
        materialLightTheme: buildTheme(Brightness.light),
        materialDarkTheme: buildTheme(Brightness.dark),
        cupertinoLightTheme: buildCupertinoTheme(Brightness.light),
        cupertinoDarkTheme: buildCupertinoTheme(Brightness.dark),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: HomeScreen(state: state),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  // Material icons, selected Material icons, SF Symbols (iOS 26+), selected SF Symbols, label.
  static const _destinations = [
    (Icons.timer_outlined, Icons.timer, 'timer', 'timer', 'Track'),
    (Icons.folder_outlined, Icons.folder, 'folder', 'folder.fill', 'Projects'),
    (Icons.settings_outlined, Icons.settings, 'gearshape', 'gearshape.fill', 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final content = IndexedStack(
      index: _index,
      children: [
        TrackScreen(state: widget.state),
        ProjectsScreen(state: widget.state),
        SettingsScreen(state: widget.state),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        if (wide) {
          return AdaptiveScaffold(
            body: MaterialScope(
              themeMode: widget.state.themeMode,
              child: Builder(
                builder: (context) {
                  final scheme = Theme.of(context).colorScheme;
                  return SafeArea(
                    child: Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _index,
                          onDestinationSelected: (i) => setState(() => _index = i),
                          labelType: NavigationRailLabelType.all,
                          leading: Padding(
                            padding: const EdgeInsets.only(top: 16, bottom: 24),
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                gradient: LinearGradient(
                                  colors: [scheme.primary, scheme.tertiary],
                                ),
                              ),
                              child: Icon(Icons.timer, color: scheme.onPrimary),
                            ),
                          ),
                          destinations: [
                            for (final d in _destinations)
                              NavigationRailDestination(
                                icon: Icon(d.$1),
                                selectedIcon: Icon(d.$2),
                                label: Text(d.$5),
                              ),
                          ],
                        ),
                        Expanded(child: content),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        }

        final ios26 = PlatformInfo.isIOS26OrHigher();
        return AdaptiveScaffold(
          bottomNavigationBar: AdaptiveBottomNavigationBar(
            selectedIndex: _index,
            onTap: (i) => setState(() => _index = i),
            items: [
              for (final d in _destinations)
                AdaptiveNavigationDestination(
                  icon: ios26 ? d.$3 : d.$1,
                  selectedIcon: ios26 ? d.$4 : d.$2,
                  label: d.$5,
                ),
            ],
          ),
          body: MaterialScope(
            themeMode: widget.state.themeMode,
            child: SafeArea(child: content),
          ),
        );
      },
    );
  }
}
