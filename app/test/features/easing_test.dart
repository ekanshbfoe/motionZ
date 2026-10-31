import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/editor/editor_controller.dart';

import '../support/fake_backend.dart';

void main() {
  test('keyframes report their easing, set on one or on all', () async {
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    final c = EditorController(
      backend: backend,
      projectId: id,
      playback: FakePlayback(),
    );
    await c.open();
    await c.addShape('rect');
    final e = c.single!.id;
    for (final at in [0, 1000, 2000]) {
      c.seek(at);
      await c.toggleKeyframe(e, 'rotation', false);
    }
    expect(c.keyframesOf(e, 'rotation').map((k) => k.atMs), [0, 1000, 2000]);
    expect(c.keyframesOf(e, 'rotation')[1].easing, {'type': 'linear'});

    const bounce = {'type': 'bounce', 'bounces': 4, 'bounciness': 0.55};
    await c.setEasing(e, 'rotation', 1000, bounce);
    expect(c.keyframesOf(e, 'rotation')[1].easing, bounce);
    expect(c.keyframesOf(e, 'rotation')[2].easing, {'type': 'linear'});

    await c.setEasing(e, 'rotation', 1000, {'type': 'hold'}, all: true);
    expect(
      c.keyframesOf(e, 'rotation').map((k) => k.easing['type']),
      everyElement('hold'),
    );
  });
}
