import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/app/settings_scope.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';

void main() {
  testWidgets('light app, editor kept dark unless turned off', (tester) async {
    final settings = AppSettings();
    await settings.setTheme('light');
    late Brightness outside, inside;
    await tester.pumpWidget(
      SettingsScope(
        settings: settings,
        child: ListenableBuilder(
          listenable: settings,
          builder: (_, _) => MaterialApp(
            theme: motionZTheme(MzPalette.light),
            darkTheme: motionZTheme(MzPalette.dark),
            themeMode: themeModeOf(settings.theme),
            home: Builder(
              builder: (context) {
                outside = Theme.of(context).brightness;
                return EditorTheme(
                  child: Builder(
                    builder: (context) {
                      inside = MzPalette.of(context).brightness;
                      return const SizedBox();
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    expect((outside, inside), (Brightness.light, Brightness.dark));
    await settings.setKeepEditorDark(false);
    await tester.pumpAndSettle();
    expect(inside, Brightness.light);
    expect(themeModeOf('system'), ThemeMode.system);
    expect(themeModeOf('odd'), ThemeMode.dark);
  });
}
