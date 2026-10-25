import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/projects/formats.dart';
import 'package:motionz/l10n/generated/app_localizations.dart';

import '../support/fake_backend.dart';

void main() {
  test('starter titles follow the app language', () {
    final starters = FakeBackend().starters();
    final de = lookupAppLocalizations(const Locale('de'));
    final hi = lookupAppLocalizations(const Locale('hi'));
    final story = starters.firstWhere((s) => s.id == 'story');
    expect(
      starterTitle(de, starters.firstWhere((s) => s.id == 'title')),
      'Titelkarte',
    );
    expect(starterTitle(hi, story), 'स्टोरी');
  });

  test('copies are named in the app language', () {
    expect(
      lookupAppLocalizations(const Locale('de')).copyOf('Promo'),
      'Promo (Kopie)',
    );
    expect(
      lookupAppLocalizations(const Locale('en')).copyOf('Promo'),
      'Promo copy',
    );
  });

  test('file names keep titles in any script', () {
    expect(safeFileName('दिवाली प्रोमो'), 'दिवाली प्रोमो');
    expect(safeFileName('Año nuevo'), 'Año nuevo');
    expect(safeFileName('a/b: c?'), 'ab c');
  });
}
