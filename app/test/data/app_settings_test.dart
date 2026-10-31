import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/settings/app_settings.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('mz-settings'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('old files load with the new defaults', () async {
    final f = File('${dir.path}/settings.json')
      ..writeAsStringSync(jsonEncode({'preview': 'sharp', 'language': 'es'}));
    final s = AppSettings(file: f);
    await s.load();
    expect((s.preview, s.language), ('sharp', 'es'));
    expect((s.theme, s.keepEditorDark, s.reduceMotion), ('dark', true, false));
    expect(s.nextFormat, const ProjectFormat());
    expect((s.projectsFilter, s.projectsSort), ('projects', 'recent'));
    expect(s.onboardingSeen, isFalse);
  });

  test('quick changes in a row leave a complete file', () async {
    final f = File('${dir.path}/settings.json');
    final s = AppSettings(file: f);
    await Future.wait([
      for (var i = 0; i < 20; i++) s.setTheme(i.isEven ? 'light' : 'dark'),
      s.setOnboardingSeen(true),
    ]);
    final again = AppSettings(file: f);
    await again.load();
    expect(again.theme, 'dark');
    expect(again.onboardingSeen, isTrue);
    expect(File('${f.path}.tmp').existsSync(), isFalse);
  });

  test('preferences persist and mistyped values fall back', () async {
    final f = File('${dir.path}/settings.json');
    final s = AppSettings(file: f);
    await s.setTheme('light');
    await s.setKeepEditorDark(false);
    await s.setReduceMotion(true);
    await s.usedFormat(const ProjectFormat(width: 1920, height: 1080, fps: 60));
    await s.setProjectsFilter('groups');
    await s.setOnboardingSeen(true);
    await s.addExportPreset(const ExportPreset('Master 4K', {'format': 'mov'}));
    await s.addExportPreset(const ExportPreset('Master 4K', {'format': 'mp4'}));
    await s.setLastExport({'format': 'gif'});
    await s.saveColor(0xFFFF7A1A);

    final again = AppSettings(file: f);
    await again.load();
    expect(
      (again.theme, again.keepEditorDark, again.reduceMotion),
      ('light', false, true),
    );
    expect(again.nextFormat.fps, 60, reason: 'remember last used is on');
    await again.setRememberLastUsed(false);
    expect(again.nextFormat, const ProjectFormat());
    expect(again.projectsFilter, 'groups');
    expect(again.onboardingSeen, isTrue);
    expect(again.exportPresets.single.options['format'], 'mp4');
    expect(again.lastExport, {'format': 'gif'});
    expect(again.savedColors, [0xFFFF7A1A]);

    f.writeAsStringSync(
      jsonEncode({
        'theme': 'purple',
        'reduceMotion': 'yes',
        'exportPresets': [1],
      }),
    );
    final bad = AppSettings(file: f);
    await bad.load();
    expect((bad.theme, bad.reduceMotion), ('dark', false));
    expect(bad.exportPresets, isEmpty);
  });

  test('the interface scale persists and stays in range', () async {
    final f = File('${dir.path}/settings.json');
    final s = AppSettings(file: f);
    expect(s.interfaceScale, 1);
    await s.setInterfaceScale(1.15);
    final again = AppSettings(file: f);
    await again.load();
    expect(again.interfaceScale, closeTo(1.15, 1e-9));
    await again.setInterfaceScale(3);
    expect(again.interfaceScale, AppSettings.maxInterfaceScale);
    f.writeAsStringSync(jsonEncode({'interfaceScale': 0.1}));
    await again.load();
    expect(again.interfaceScale, AppSettings.minInterfaceScale);
    f.writeAsStringSync(jsonEncode({'interfaceScale': 'big'}));
    final bad = AppSettings(file: f);
    await bad.load();
    expect(bad.interfaceScale, 1);
  });

  test('favourite and recent effects persist; Recent keeps 20', () async {
    final f = File('${dir.path}/settings.json');
    final s = AppSettings(file: f);
    await s.toggleFavouriteEffect('a');
    await s.toggleFavouriteEffect('b');
    await s.toggleFavouriteEffect('a');
    for (var i = 0; i < 25; i++) {
      await s.usedEffect('fx$i');
    }
    await s.usedEffect('fx3');
    final again = AppSettings(file: f);
    await again.load();
    expect(again.favouriteEffects, ['b']);
    expect(again.recentEffects.length, 20);
    expect(again.recentEffects.take(2), ['fx3', 'fx24']);
  });
}
