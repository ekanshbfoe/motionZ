import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../data/fonts/font_manager.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../editor/editor_page.dart';
import '../editor/playback.dart';
import '../projects/library.dart';

enum ShellTab { home, projects, templates, settings }

/// What the tabs can ask of the shell.
class ShellScope extends InheritedWidget {
  const ShellScope({
    super.key,
    required this.library,
    required this.goTo,
    required this.openEditor,
    required this.searchRequests,
    this.currentTab,
    this.allProjectsRequests,
    this.backHandlers,
    required super.child,
  });

  final ProjectLibrary library;

  /// Bumped each time something asks the Projects tab to open its search.
  final ValueListenable<int> searchRequests;

  /// Bumped each time something asks the Projects tab to show all projects (Home's View all),
  /// whatever filter it was left on.
  final ValueListenable<int>? allProjectsRequests;

  /// Tabs add a handler here to use Back themselves first (closing a search); it returns
  /// whether it did.
  final List<bool Function()>? backHandlers;

  /// The tab on screen (tabs stay alive while hidden and may refresh when shown).
  final ValueListenable<ShellTab>? currentTab;

  /// Switches tabs; `search` opens the Projects search straight away, `allProjects` its
  /// Projects filter.
  final void Function(ShellTab tab, {bool search, bool allProjects}) goTo;

  /// Opens a project in the editor and refreshes the library when it closes.
  final Future<void> Function(String projectId) openEditor;

  static ShellScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>()!;

  static ShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope old) => library != old.library;
}

/// The app's frame (P15): four tabs under a floating nav, Home · Projects · Templates ·
/// Settings. Tabs keep their state while hidden.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.library,
    required this.tabs,
    this.playback = const EnginePlayback(),
    this.previewEnabled = true,
    this.fonts,
    this.initial = ShellTab.home,
  });

  final ProjectLibrary library;

  /// The page for each tab.
  final Map<ShellTab, WidgetBuilder> tabs;
  final Playback playback;

  /// Widget tests run without the native preview.
  final bool previewEnabled;
  final FontManager? fonts;
  final ShellTab initial;

  @override
  State<AppShell> createState() => AppShellState();
}

class AppShellState extends State<AppShell> {
  late ShellTab _tab = widget.initial;

  /// Bumped to ask the Projects tab to open its search.
  final searchRequests = ValueNotifier<int>(0);
  final allProjectsRequests = ValueNotifier<int>(0);
  final backHandlers = <bool Function()>[];
  late final currentTab = ValueNotifier<ShellTab>(widget.initial);

  ShellTab get tab => _tab;

  @override
  void initState() {
    super.initState();
    widget.library.refresh();
  }

  @override
  void dispose() {
    searchRequests.dispose();
    allProjectsRequests.dispose();
    currentTab.dispose();
    super.dispose();
  }

  void goTo(ShellTab t, {bool search = false, bool allProjects = false}) {
    setState(() => _tab = t);
    currentTab.value = t;
    if (allProjects) allProjectsRequests.value++;
    if (search) searchRequests.value++;
  }

  /// One editor at a time: the engine has a single open project, so a second editor (a double
  /// tap, or a file arriving while editing) would close the first one's project under it.
  bool _editing = false;

  Future<void> openEditor(String id) async {
    if (_editing) return;
    _editing = true;
    try {
      await _pushEditor(id);
    } finally {
      _editing = false;
    }
  }

  Future<void> _pushEditor(String id) async {
    final closing = Completer<Future<void>>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorTheme(
          child: EditorPage(
            backend: widget.library.backend,
            projectId: id,
            playback: widget.playback,
            showPreview: widget.previewEnabled,
            fonts: widget.fonts,
            onClosed: closing.complete,
          ),
        ),
      ),
    );
    // The list shows the saved project: wait for the editor to finish saving it.
    await (await closing.future);
    await widget.library.refresh();
  }

  @override
  Widget build(BuildContext context) => ShellScope(
    library: widget.library,
    goTo: goTo,
    openEditor: openEditor,
    searchRequests: searchRequests,
    currentTab: currentTab,
    allProjectsRequests: allProjectsRequests,
    backHandlers: backHandlers,
    child: PopScope(
      // Back from another tab returns Home before leaving the app; a tab may use it first.
      canPop: _tab == ShellTab.home,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        for (final h in backHandlers.reversed) {
          if (h()) return;
        }
        goTo(ShellTab.home);
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: _tab.index,
          children: [
            for (final t in ShellTab.values)
              KeyedSubtree(
                key: ValueKey(t),
                child: (widget.tabs[t] ?? (_) => const SizedBox())(context),
              ),
          ],
        ),
        bottomNavigationBar: _NavBar(tab: _tab, onTab: goTo),
      ),
    ),
  );
}

/// The floating nav: the current tab is an orange pill with its name, the others icons only.
class _NavBar extends StatelessWidget {
  const _NavBar({required this.tab, required this.onTab});

  final ShellTab tab;
  final void Function(ShellTab, {bool search}) onTab;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final items = [
      (ShellTab.home, Icons.home_outlined, Icons.home, l.navHome),
      (
        ShellTab.projects,
        Icons.video_library_outlined,
        Icons.video_library,
        l.navProjects,
      ),
      (
        ShellTab.templates,
        Icons.dashboard_outlined,
        Icons.dashboard,
        l.navTemplates,
      ),
      (ShellTab.settings, Icons.settings_outlined, Icons.settings, l.settings),
    ];
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: p.card,
            border: Border.all(color: p.line),
            borderRadius: const BorderRadius.all(MzRadius.xl),
            boxShadow: const [
              BoxShadow(
                color: MzColors.shadow,
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              for (final (t, icon, active, label) in items)
                Expanded(
                  flex: t == tab ? 17 : 10,
                  child: Semantics(
                    selected: t == tab,
                    button: true,
                    label: label,
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: Key('tab-${t.name}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTab(t),
                      child: AnimatedContainer(
                        duration: MzMotion.of(context, MzMotion.medium),
                        curve: MzMotion.standard,
                        height: MzSize.regular,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: t == tab ? p.accent : Colors.transparent,
                          borderRadius: const BorderRadius.all(MzRadius.l),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              t == tab ? active : icon,
                              size: 22,
                              color: t == tab ? p.onAccent : p.textMuted,
                            ),
                            if (t == tab) ...[
                              const SizedBox(width: 6),
                              // Long labels (German) shrink to fit instead of fading out.
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    softWrap: false,
                                    style: MzType.body(
                                      size: 12,
                                      color: p.onAccent,
                                      weight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stands in for a tab that is still being built.
class ComingSoonTab extends StatelessWidget {
  const ComingSoonTab({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title.toUpperCase(),
                style: MzType.display(24, color: p.text),
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.comingSoon,
                style: MzType.body(color: p.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
