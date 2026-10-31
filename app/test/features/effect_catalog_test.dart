import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/editor/effects/effect_catalog.dart';

FxEntry fx(
  String id,
  String name,
  String category, {
  List<String> tags = const [],
}) => FxEntry({'id': id, 'name': name, 'category': category, 'tags': tags});

void main() {
  test(
    'Gold spellings fold into our categories; themed families are Looks',
    () {
      expect(fx('a', 'A', 'distortion').group, 'distort');
      expect(fx('a', 'A', 'Move/Transform').group, 'transform');
      expect(fx('a', 'A', 'procedural').group, 'generate');
      expect(fx('a', 'A', 'Colour').group, 'color');
      expect(fx('a', 'A', 'mystery').group, 'other');
      final g = fx('a', 'A', 'glowUp');
      expect((g.look, g.group), ('glowUp', 'looks'));
    },
  );

  test('brand prefixes are dropped from names', () {
    expect(displayName('GM Deep Glow'), 'Deep Glow');
    expect(displayName('un.VHS'), 'VHS');
    expect(displayName('Glow'), 'Glow');
  });

  test('search finds everyday words through synonyms, names first', () {
    final all = [
      fx('w', '2D Camera Wiggle', 'transform'),
      fx('s', 'Impact Shake', 'transform'),
      fx('b', 'Blur', 'blur', tags: ['soft']),
    ];
    expect(search(all, 'shake').map((e) => e.id), ['s', 'w']);
    expect(search(all, 'soft').map((e) => e.id), ['b']);
    expect(search(all, ' '), isEmpty);
  });
}
