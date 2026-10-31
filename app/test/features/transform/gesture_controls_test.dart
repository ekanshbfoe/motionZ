import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/editor/transform/gesture_controls.dart';

Widget _host(Widget child) => MaterialApp(
  theme: motionZTheme(MzPalette.dark),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  test('snap and turn labels', () {
    expect(snapTo(22, 15), 15);
    expect(snapTo(23, 15), 30);
    expect(snapTo(7.3, 0), 7.3);
    String turns(int t, int r) => '$t turn + $r°';
    expect(turnsLabel(45, turns), '45°');
    expect(turnsLabel(405, turns), '1 turn + 45°');
    expect(turnsLabel(-405, turns), '−1 turn + 45°');
    expect(turnsLabel(-45, turns), '−45°');
  });

  testWidgets('the ruler follows a drag and reports start and end', (t) async {
    var v = 100.0;
    final events = <String>[];
    await t.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          height: 56,
          child: StatefulBuilder(
            builder: (context, set) => ScrubRuler(
              value: v,
              label: 'Scale',
              readout: '${v.round()}%',
              min: 0,
              onChanged: (x) => set(() => v = x),
              onStart: () => events.add('start'),
              onEnd: () => events.add('end'),
            ),
          ),
        ),
      ),
    );
    await t.drag(find.byType(ScrubRuler), const Offset(-60, 0));
    await t.pump();
    expect(v, lessThan(100));
    expect(events, ['start', 'end']);
    await t.drag(find.byType(ScrubRuler), const Offset(-2000, 0));
    expect(v, 0, reason: 'clamped to min');
  });

  testWidgets('the dial counts past a full turn and snaps', (t) async {
    var deg = 350.0;
    await t.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, set) => RotationDial(
            degrees: deg,
            label: 'Rotation',
            snap: true,
            onChanged: (x) => set(() => deg = x),
          ),
        ),
      ),
    );
    final c = t.getCenter(find.byType(RotationDial));
    // From the top (0°) a quarter turn clockwise to the right (90°).
    final g = await t.startGesture(c + const Offset(0, -60));
    for (var i = 1; i <= 9; i++) {
      final a = i * 10 * 3.14159265 / 180;
      await g.moveTo(c + Offset(60 * _sin(a), -60 * _cos(a)));
    }
    await g.up();
    expect(deg, 435, reason: '350 + 90, snapped to 15°');
  });

  testWidgets('two fingers move the pad at a quarter speed', (t) async {
    final moves = <Offset>[];
    await t.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          height: 150,
          child: DragPad(semanticLabel: 'Move', onDelta: moves.add),
        ),
      ),
    );
    final c = t.getCenter(find.byType(DragPad));
    final one = await t.startGesture(c);
    await one.moveBy(const Offset(40, 0));
    await one.moveBy(const Offset(40, 0));
    await one.up();
    final dx1 = moves.fold(0.0, (s, o) => s + o.dx);
    moves.clear();
    final a = await t.startGesture(c, pointer: 1);
    final b = await t.startGesture(c + const Offset(0, 40), pointer: 2);
    for (var i = 0; i < 2; i++) {
      await a.moveBy(const Offset(40, 0));
      await b.moveBy(const Offset(40, 0));
    }
    await a.up();
    await b.up();
    final dx2 = moves.fold(0.0, (s, o) => s + o.dx);
    expect(dx2, lessThan(dx1 / 2));
  });
}

double _sin(double a) => (a - a * a * a / 6 + a * a * a * a * a / 120);
double _cos(double a) => (1 - a * a / 2 + a * a * a * a / 24);
