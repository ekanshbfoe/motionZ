import 'app/orientation.dart';
import 'data/platform/incoming_files.dart';

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';

import 'app/services.dart';
import 'app/settings_scope.dart';
import 'data/diagnostics/diagnostics.dart';
import 'data/export/export_platform.dart';
import 'data/fonts/font_manager.dart';
import 'data/projects/editor_backend.dart';
import 'data/settings/app_settings.dart';
import 'design/scale.dart';
import 'design/theme.dart';
import 'design/tokens.dart';
import 'features/home/home_tab.dart';
import 'features/projects/library.dart';
import 'features/projects/projects_tab.dart';
import 'features/onboarding/onboarding_page.dart';
import 'features/settings/settings_page.dart';
import 'features/shell/app_shell.dart';
import 'features/templates/templates_tab.dart';
import 'l10n/l10n.dart';
import 'src/rust/api/perf.dart' as perf;
import 'src/rust/api/project.dart' as projects;
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  final services = await start();
  FlutterError.onError = (details) => services.crashes.record(
    details.exception,
    details.stack ?? StackTrace.current,
  );
  PlatformDispatcher.instance.onError = (error, stack) {
    services.crashes.record(error, stack, fatal: true);
    return true;
  };
}

bool _engineReady = false;

/// Starts the engine and the app. Tests call this directly (optionally with another home screen)
/// so the test framework keeps its own error handlers.
Future<AppServices> start({Widget? home}) async {
  WidgetsFlutterBinding.ensureInitialized();
  final view = PlatformDispatcher.instance.views.firstOrNull;
  if (view != null) {
    await SystemChrome.setPreferredOrientations(
      orientationsFor(view.physicalSize / view.devicePixelRatio),
    );
  }
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Archivo',
    ], await rootBundle.loadString('assets/fonts/Archivo-OFL.txt'));
    // The picture shapes (mz-vector `shapes/icons.rs`).
    yield LicenseEntryWithLineBreaks(
      const ['Material Symbols'],
      await rootBundle.loadString(
        'assets/licenses/MaterialSymbols-Apache-2.0.txt',
      ),
    );
  });
  if (!_engineReady) {
    await RustLib.init();
    _engineReady = true;
  }
  final services = await AppServices.local();
  final user = services.auth.currentUser;
  await projects.projectsInit(
    userRoot: services.storage.userDir(user.id).path,
    cacheDir: services.storage.cacheRoot.path,
    deviceId: await _deviceId(services),
  );
  final fonts = FontManager(
    dir: services.storage.fontsDir(),
    backend: const EngineBackend(),
  );
  // Fonts downloaded earlier render from the first frame.
  await fonts.registerDownloaded();
  final settings = AppSettings(
    file: File('${services.storage.deviceSettingsDir().path}/settings.json'),
    applyPreview: (p) => perf.perfSetPreviewPreference(preference: p),
  );
  await settings.load();
  runApp(
    ServicesScope(
      services: services,
      child: MotionZApp(home: home, fonts: fonts, settings: settings),
    ),
  );
  return services;
}

/// A random id for this installation, kept in device settings (identifies edits for future sync).
Future<String> _deviceId(AppServices services) async {
  final f = File('${services.storage.deviceSettingsDir().path}/device_id');
  try {
    if (await f.exists()) return (await f.readAsString()).trim();
    await f.parent.create(recursive: true);
    final r = Random.secure();
    final id = List.generate(
      16,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await f.writeAsString(id, flush: true);
    return id;
  } on FileSystemException {
    return 'unknown';
  }
}

class MotionZApp extends StatelessWidget {
  MotionZApp({super.key, this.home, this.fonts, this.settings});
  final Widget? home;
  final FontManager? fonts;
  final AppSettings? settings;
  final library = ProjectLibrary(backend: const EngineBackend());

  Widget _settingsPage(BuildContext context) {
    final services = ServicesScope.of(context);
    final storage = services.storage;
    final cache = storage.cacheRoot.path;
    return SettingsPage(
      settings: settings!,
      caches: DirectoryCacheInspector({
        'proxies': storage.proxiesDir(),
        'thumbnails': storage.thumbnailsDir(),
        'audio': Directory('$cache/pcm'),
        'exports': Directory('$cache/exports'),
        'incoming': Directory('$cache/incoming'),
      }),
      shareDiagnostics: () async {
        final s = perf.perfSnapshot();
        final out = await writeDiagnosticsReport(
          out: File(
            '${(await getTemporaryDirectory()).path}/exports/diagnostics.txt',
          ),
          crashLog: File('${storage.diagnosticsDir().path}/crash.log'),
          device: {
            'sdk': s.sdk,
            'ram MB': s.ramMb,
            'GPU': s.gpuRenderer,
            'scores':
                'gpu ${s.scoreGpu} decode ${s.scoreDecode} cpu ${s.scoreCpu} memory ${s.scoreMemory}',
            'preview': settings!.preview,
          },
        );
        await MethodChannelExportPlatform().share(out.path, 'text/plain');
      },
      replayIntro: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (c) => OnboardingPage(onDone: () => Navigator.of(c).pop()),
        ),
      ),
      deviceInfo: () {
        final s = perf.perfSnapshot();
        return 'Android SDK ${s.sdk} · ${s.ramMb} MB RAM · ${s.gpuRenderer}';
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = settings;
    Widget app(String? language) => MaterialApp(
      title: 'motionZ',
      theme: motionZTheme(MzPalette.light),
      darkTheme: motionZTheme(MzPalette.dark),
      themeMode: themeModeOf(s?.theme ?? 'dark'),
      builder: (context, child) => MzScaledApp(
        userScale: s?.interfaceScale ?? 1,
        child: MzReduceMotion(reduce: s?.reduceMotion ?? false, child: child!),
      ),
      locale: language == null ? null : Locale(language),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home:
          home ??
          _FirstRun(
            settings: s,
            child: AppShell(
              library: library,
              fonts: fonts,
              tabs: {
                ShellTab.home: (_) =>
                    HomeTab(incoming: MethodChannelIncomingFiles()),
                ShellTab.projects: (_) => const ProjectsTab(),
                ShellTab.templates: (_) => const TemplatesTab(),
                ShellTab.settings: (c) => s == null
                    ? ComingSoonTab(title: c.l10n.settings)
                    : _settingsPage(c),
              },
            ),
          ),
    );
    return s == null
        ? app(null)
        : SettingsScope(
            settings: s,
            child: ListenableBuilder(
              listenable: s,
              builder: (_, _) => app(s.language),
            ),
          );
  }
}

/// Shows the intro until it has been seen once, then the app.
class _FirstRun extends StatelessWidget {
  const _FirstRun({required this.settings, required this.child});
  final AppSettings? settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    if (s == null || s.onboardingSeen) return child;
    return OnboardingPage(onDone: () => s.setOnboardingSeen(true));
  }
}
