import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/templates/templates_tab.dart';

import '../support/fake_backend.dart';
import '../support/shell_host.dart';

void main() {
  testWidgets('a template starts a project in the editor', (tester) async {
    final backend = FakeBackend();
    await tester.pumpWidget(
      shellApp(
        {ShellTab.templates: (_) => const TemplatesTab()},
        backend: backend,
        initial: ShellTab.templates,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Title card'), findsOneWidget);
    expect(find.text('16:9 · 1080p'), findsOneWidget);
    await tester.tap(find.byKey(const Key('template-story')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('createStarter story'));
  });
}
