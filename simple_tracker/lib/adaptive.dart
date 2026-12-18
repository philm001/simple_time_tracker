import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// adaptive_platform_ui only covers iOS and Android; desktop keeps plain Material widgets.
bool get isMobileAdaptive => PlatformInfo.isIOS || PlatformInfo.isAndroid;

/// iOS runs under CupertinoApp, so Material-based widgets need a theme and Material ancestor.
class MaterialScope extends StatelessWidget {
  const MaterialScope({super.key, required this.themeMode, required this.child});

  final ThemeMode themeMode;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!PlatformInfo.isIOS) return child;
    final brightness = switch (themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    return Theme(
      data: buildTheme(brightness),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// Segmented choice: native control on iOS/Android, Material SegmentedButton on desktop.
class AdaptiveChoice<T> extends StatelessWidget {
  const AdaptiveChoice({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final keys = options.keys.toList();
    return SizedBox(
      width: double.infinity,
      child: isMobileAdaptive
          ? AdaptiveSegmentedControl(
              labels: options.values.toList(),
              selectedIndex: keys.indexOf(value),
              onValueChanged: (i) => onChanged(keys[i]),
            )
          : SegmentedButton<T>(
              segments: [
                for (final e in options.entries)
                  ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {value},
              onSelectionChanged: (s) => onChanged(s.first),
            ),
    );
  }
}

/// Returns true if the user picked the confirm action.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = true,
  String sfSymbol = 'exclamationmark.triangle',
  IconData icon = Icons.warning_amber_rounded,
}) async {
  var confirmed = false;
  await AdaptiveAlertDialog.show(
    context: context,
    title: title,
    message: message,
    icon: PlatformInfo.isIOS26OrHigher() ? sfSymbol : icon,
    iconSize: 36,
    actions: [
      AlertAction(
        title: cancelLabel,
        style: AlertActionStyle.cancel,
        onPressed: () {},
      ),
      AlertAction(
        title: confirmLabel,
        style: destructive ? AlertActionStyle.destructive : AlertActionStyle.primary,
        onPressed: () => confirmed = true,
      ),
    ],
  );
  return confirmed;
}

void showMessage(
  BuildContext context,
  String message, {
  AdaptiveSnackBarType type = AdaptiveSnackBarType.info,
}) =>
    AdaptiveSnackBar.show(context, message: message, type: type);
