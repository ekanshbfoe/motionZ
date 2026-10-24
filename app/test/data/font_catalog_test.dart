import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/fonts/font_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled catalog loads, searches and picks weights', () async {
    final c = await FontCatalog.load();
    expect(c.fonts.length, greaterThan(1000));
    expect(c.categories, contains('Handwriting'));
    final roboto = c.byFamily('roboto')!;
    expect(roboto.weights, contains(700));
    expect(roboto.weightAxis, isNotNull);
    final lobster = c.byFamily('Lobster')!;
    expect(lobster.nearestWeight(700), 400);
    final mono = c.search('mono', category: 'Monospace');
    expect(mono, isNotEmpty);
    expect(mono.every((f) => f.category == 'Monospace'), isTrue);
  });
}
