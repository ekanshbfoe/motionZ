import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/shell/app_shell.dart';

import '../support/shell_host.dart';

void main() {
  testWidgets('the floating nav switches tabs and Back returns Home', (
    tester,
  ) async {
    late ShellScope scope;
    await tester.pumpWidget(
      shellApp({
        ShellTab.home: (c) => Builder(
          builder: (c) {
            scope = ShellScope.of(c);
            return const Text('home page');
          },
        ),
        ShellTab.projects: (_) => const Text('projects page'),
        ShellTab.templates: (_) => const Text('templates page'),
        ShellTab.settings: (_) => const Text('settings page'),
      }),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Home'),
      findsOneWidget,
      reason: 'the active tab is labelled',
    );
    expect(find.text('Projects'), findsNothing);

    await tester.tap(find.byKey(const Key('tab-projects')));
    await tester.pumpAndSettle();
    expect(find.text('Projects'), findsOneWidget);
    expect(
      tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
      ShellTab.projects.index,
    );

    scope.goTo(ShellTab.settings);
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });
}
