import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:motionz/app/settings_scope.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/projects/library.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/l10n/generated/app_localizations.dart';

import 'fake_backend.dart';

/// The app shell around `tabs`, on a fake backend, as widget tests need it.
Widget shellApp(
  Map<ShellTab, WidgetBuilder> tabs, {
  FakeBackend? backend,
  ProjectLibrary? library,
  AppSettings? settings,
  MzPalette palette = MzPalette.dark,
  ShellTab initial = ShellTab.home,
  Locale? locale,
}) {
  final s = settings ?? AppSettings();
  final app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: motionZTheme(palette),
    builder: (_, child) => ListenableBuilder(
      listenable: s,
      builder: (_, _) =>
          MzScaledApp(userScale: s.interfaceScale, child: child!),
    ),
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: AppShell(
      library: library ?? ProjectLibrary(backend: backend ?? FakeBackend()),
      previewEnabled: false,
      playback: FakePlayback(),
      tabs: tabs,
      initial: initial,
    ),
  );
  return SettingsScope(settings: s, child: app);
}
