import 'package:flutter/material.dart';

import '../data/settings/app_settings.dart';
import '../design/theme.dart';
import '../design/tokens.dart';

/// Makes the device settings available below the app root, rebuilding readers when they change.
class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({
    super.key,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  static AppSettings? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()?.notifier;
}

/// `ThemeMode` for the `theme` setting.
ThemeMode themeModeOf(String theme) => switch (theme) {
  'light' => ThemeMode.light,
  'system' => ThemeMode.system,
  _ => ThemeMode.dark,
};

/// Wraps the editor: it stays dark while "Keep editor dark" is on, whatever the app theme
/// (ADR-0021).
class EditorTheme extends StatelessWidget {
  const EditorTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keepDark = SettingsScope.maybeOf(context)?.keepEditorDark ?? true;
    if (!keepDark || Theme.of(context).brightness == Brightness.dark) {
      return child;
    }
    return Theme(data: motionZTheme(MzPalette.dark), child: child);
  }
}
