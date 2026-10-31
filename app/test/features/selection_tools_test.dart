import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/editor/editor_controller.dart';

import '../support/fake_backend.dart';

void main() {
  Future<(EditorController, FakeBackend)> open() async {
    final b = FakeBackend();
    final id = await b.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    final c = EditorController(
      backend: b,
      projectId: id,
      playback: FakePlayback(),
    );
    await c.open();
    for (final x in [200.0, 500.0, 900.0]) {
      await c.addShape('rect');
      b.p.elements.last
        ..x = x
        ..y = x;
    }
    return (c, b);
  }

  test('align and distribute move layers by their frames', () async {
    final (c, b) = await open();
    c.selectAll();
    await c.align('left');
    expect(b.p.elements.map((e) => e.x), everyElement(200));
    await c.align('hcenter', toCanvas: true);
    expect(b.p.elements.map((e) => e.x), everyElement(540));
    b.p.elements[1].y = 300;
    await c.distribute(vertical: true);
    expect(b.p.elements[1].y, 550, reason: 'halfway between 200 and 900');
  });

  test('copy, paste, copy style and line up', () async {
    final (c, b) = await open();
    c.select([b.p.elements.first.id]);
    await c.copySelected();
    expect(EditorController.clipboard, isNotNull);
    await c.paste();
    expect(b.p.elements, hasLength(4));
    expect(b.p.elements.last.selected, isTrue);

    b.p.elements.first.style['shadow'] = {'blur': 8};
    b.p.elements.first.style['geometry'] = {'type': 'rect'};
    c.select([b.p.elements.first.id]);
    c.copyStyle();
    expect(EditorController.styleClipboard!.keys, contains('shadow'));
    expect(EditorController.styleClipboard!.keys, isNot(contains('geometry')));

    final ids = [for (final e in b.p.elements.take(3)) e.id];
    c.select(ids);
    await c.lineUp();
    final clips = b.p.elements.take(3).toList();
    expect(clips[1].start, clips[0].end);
    expect(clips[2].start, clips[1].end);
  });
}
