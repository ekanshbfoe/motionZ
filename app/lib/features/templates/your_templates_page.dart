import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../editor/editor_controller.dart' show EditorController;
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../projects/library.dart';
import '../projects/project_actions.dart';
import '../projects/project_card.dart';
import '../projects/time_ago.dart';
import '../shell/app_shell.dart';
import '../projects/create_flow.dart' show reportFailure;

/// Opens Your templates from anywhere inside the shell.
Future<void> openYourTemplates(BuildContext context) {
  final shell = ShellScope.of(context);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => YourTemplatesPage(
        library: shell.library,
        openEditor: shell.openEditor,
      ),
    ),
  );
}

/// Your templates (ADR-0022): `.mzp` packages imported once and projects saved for reuse.
/// Tapping one starts a new project from it; the template itself never changes.
class YourTemplatesPage extends StatefulWidget {
  const YourTemplatesPage({
    super.key,
    required this.library,
    required this.openEditor,
  });

  final ProjectLibrary library;
  final Future<void> Function(String projectId) openEditor;

  @override
  State<YourTemplatesPage> createState() => _YourTemplatesPageState();
}

enum _Filter { all, imported, saved }

class _YourTemplatesPageState extends State<YourTemplatesPage> {
  var _filter = _Filter.all;
  var _byName = false;

  /// The search text, or null while the search field is closed.
  String? _query;

  /// The template just imported, ringed for a moment.
  String? _fresh;
  Timer? _freshTimer;

  ProjectLibrary get _library => widget.library;

  @override
  void dispose() {
    _freshTimer?.cancel();
    super.dispose();
  }

  void _snack(SnackBar bar) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(bar);

  Future<void> _import() async {
    final l = context.l10n;
    try {
      final id = await _library.pickTemplate();
      if (id == null || !mounted) return;
      // Missing when the list could not be read again after the import.
      final t = _library.templates.where((x) => x.id == id).firstOrNull;
      if (t == null) return;
      setState(() => _fresh = id);
      _freshTimer?.cancel();
      _freshTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _fresh = null);
      });
      _snack(
        SnackBar(
          key: const Key('templateAdded'),
          // A snackbar with an action stays until dismissed unless told otherwise.
          persist: false,
          duration: const Duration(seconds: 4),
          content: Text(l.templateAdded(t.title)),
          action: SnackBarAction(
            label: l.useTemplate,
            onPressed: () => _use(t),
          ),
        ),
      );
    } on NotAPackage catch (e) {
      if (!mounted) return;
      final again = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          key: const Key('notMzp'),
          icon: Icon(Icons.block, color: MzPalette.of(context).danger),
          title: Text(c.l10n.notMzpTitle),
          content: Text(c.l10n.notMzpBody(e.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(c.l10n.cancel),
            ),
            FilledButton(
              key: const Key('chooseAnother'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(c.l10n.chooseAnother),
            ),
          ],
        ),
      );
      if (again == true && mounted) await _import();
    } catch (e) {
      if (mounted) {
        _snack(
          SnackBar(
            content: Text(l.editFailed(EditorController.describeError(e))),
          ),
        );
      }
    }
  }

  void _xml() {
    final p = MzPalette.of(context);
    _snack(
      SnackBar(
        key: const Key('xmlSoon'),
        duration: const Duration(milliseconds: 2500),
        content: Row(
          children: [
            Icon(Icons.schedule, size: MzSize.iconM, color: p.accent),
            const SizedBox(width: 12),
            Expanded(child: Text(context.l10n.xmlComingSoon)),
          ],
        ),
      ),
    );
  }

  Future<void> _use(ProjectInfo t) => reportFailure(context, () async {
    final id = await _library.useTemplate(t);
    await widget.openEditor(id);
  });

  Future<void> _menu(ProjectInfo t) async {
    final l = context.l10n;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) {
        final p = MzPalette.of(c);
        Widget row(
          String key,
          IconData icon,
          String title, {
          Color? color,
          String? hint,
        }) => ListTile(
          key: Key('templateAction-$key'),
          leading: Icon(icon, color: color),
          title: Text(
            title,
            style: MzType.body(
              size: 15,
              weight: FontWeight.w600,
              color: color ?? p.text,
            ),
          ),
          subtitle: hint == null
              ? null
              : Text(hint, style: MzType.body(size: 12, color: p.textMuted)),
          onTap: () => Navigator.pop(c, key),
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        height: 64,
                        child: ProjectCover(
                          project: t,
                          library: _library,
                          radius: 8,
                          chips: false,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MzType.title(color: p.text),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _subtitle(c, t),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: MzType.body(size: 12, color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.line),
                row(
                  'use',
                  Icons.add_circle_outline,
                  l.newProjectFromTemplate,
                  color: p.accentText,
                ),
                row('rename', Icons.drive_file_rename_outline, l.rename),
                row('share', Icons.ios_share, l.shareMzp),
                row(
                  'remove',
                  Icons.delete_outline,
                  l.removeFromLibrary,
                  color: MzPalette.of(context).danger,
                  hint: l.removeFromLibraryHint,
                ),
              ],
            ),
          ),
        );
      },
    );
    if (action == null || !mounted) return;
    try {
      switch (action) {
        case 'use':
          await _use(t);
        case 'rename':
          final name = await askName(
            context,
            title: l.renameTitle,
            initial: t.title,
          );
          if (name != null) await _library.rename(t, name);
        case 'share':
          await _library.sharePackage(t);
        case 'remove':
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(c.l10n.removeTemplateTitle(t.title)),
              content: Text(c.l10n.removeFromLibraryHint),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(c.l10n.cancel),
                ),
                FilledButton(
                  key: const Key('confirmRemoveTemplate'),
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(c.l10n.remove),
                ),
              ],
            ),
          );
          if (ok == true) await _library.delete(t);
      }
    } catch (e) {
      final reason = EditorController.describeError(e);
      if (mounted) {
        _snack(
          SnackBar(
            content: Text(
              action == 'share'
                  ? l.packageFailed(reason)
                  : l.editFailed(reason),
            ),
          ),
        );
      }
    }
  }

  static String _subtitle(BuildContext context, ProjectInfo t) {
    final l = context.l10n;
    if (t.templateSource == 'saved') {
      final from = t.templateFrom;
      return from == null
          ? l.templateSavedWhen(timeAgo(l, t.addedAt))
          : l.templateSavedFrom(from);
    }
    return l.templateImportedWhen(timeAgo(l, t.addedAt));
  }

  bool _matches(ProjectInfo t) {
    final q = _query?.trim().toLowerCase() ?? '';
    final source = switch (_filter) {
      _Filter.all => true,
      _Filter.imported => t.templateSource != 'saved',
      _Filter.saved => t.templateSource == 'saved',
    };
    return source && (q.isEmpty || t.title.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Back closes the search before it leaves the page.
    canPop: _query == null,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) setState(() => _query = null);
    },
    child: ListenableBuilder(
      listenable: _library,
      builder: (context, _) => _build(context),
    ),
  );

  Widget _build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final all = _library.templates;
    final saved = all.where((t) => t.templateSource == 'saved').length;
    final shown = all.where(_matches).toList();
    if (_byName) {
      shown.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _header(context)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Text(
                  l.yourTemplatesHint,
                  style: MzType.body(size: 13, color: p.textMuted),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _ActionTile(
                          key: const Key('importMzp'),
                          icon: Icons.file_open_outlined,
                          title: l.importMzp,
                          hint: l.importMzpHint,
                          primary: true,
                          onTap: _import,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActionTile(
                          key: const Key('uploadXml'),
                          icon: Icons.data_object,
                          title: l.uploadXml,
                          hint: l.uploadXmlHint,
                          badge: l.comingSoonBadge,
                          onTap: _xml,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (all.isEmpty)
              SliverToBoxAdapter(child: _empty(context))
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final (f, label, icon, n) in [
                                (_Filter.all, l.templatesAll, null, all.length),
                                (
                                  _Filter.imported,
                                  l.templatesImported,
                                  Icons.download,
                                  all.length - saved,
                                ),
                                (
                                  _Filter.saved,
                                  l.templatesSaved,
                                  Icons.bookmark_outline,
                                  saved,
                                ),
                              ]) ...[
                                MzChip(
                                  key: Key('templateFilter-${f.name}'),
                                  label: '$label $n',
                                  icon: icon,
                                  selected: _filter == f,
                                  onTap: () => setState(() => _filter = f),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                      ),
                      MzIconButton(
                        key: const Key('templateSort'),
                        icon: Icons.swap_vert,
                        size: 40,
                        tooltip: l.sortBy(_byName ? l.sortName : l.sortRecent),
                        onPressed: () => setState(() => _byName = !_byName),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: MzSectionLabel(
                  _byName ? l.sortName : l.recentlyAdded,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                ),
              ),
              if (shown.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    key: const Key('templatesNoMatch'),
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                    child: Text(
                      (_query ?? '').trim().isEmpty
                          ? l.templatesFilterEmpty
                          : l.noMatches(_query!.trim()),
                      textAlign: TextAlign.center,
                      style: MzType.body(size: 13, color: p.textMuted),
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1,
                  ),
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final t = shown[i];
                    return _TemplateCard(
                      template: t,
                      library: _library,
                      subtitle: _subtitle(context, t),
                      fresh: t.id == _fresh,
                      onUse: () => _use(t),
                      onMenu: () => _menu(t),
                    );
                  },
                ),
              ),
            ],
            SliverToBoxAdapter(
              child: SizedBox(
                height: MediaQuery.paddingOf(context).bottom + 24,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final searching = _query != null;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          const BackButton(key: Key('templatesBack')),
          Expanded(
            child: searching
                ? TextField(
                    key: const Key('templateSearch'),
                    autofocus: true,
                    style: MzType.body(color: p.text),
                    decoration: InputDecoration(
                      hintText: l.searchTemplates,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  )
                : Text(
                    l.yourTemplates.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.display(18, color: p.text),
                  ),
          ),
          MzIconButton(
            key: const Key('templateSearchToggle'),
            icon: searching ? Icons.close : Icons.search,
            size: 40,
            tooltip: searching
                ? MaterialLocalizations.of(context).closeButtonTooltip
                : l.searchTemplates,
            onPressed: () => setState(() => _query = searching ? null : ''),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return Container(
      key: const Key('noTemplates'),
      margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        border: Border.all(color: p.line, width: 2),
        borderRadius: const BorderRadius.all(MzRadius.l),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: p.raised,
              borderRadius: const BorderRadius.all(MzRadius.l),
            ),
            child: Icon(
              Icons.collections_bookmark_outlined,
              size: 28,
              color: p.textMuted,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l.noTemplates.toUpperCase(),
            textAlign: TextAlign.center,
            style: MzType.display(16, color: p.text),
          ),
          const SizedBox(height: 8),
          Text(
            l.noTemplatesHint,
            textAlign: TextAlign.center,
            style: MzType.body(size: 13, color: p.textMuted),
          ),
        ],
      ),
    );
  }
}

/// One of the two "add to the library" tiles.
class _ActionTile extends StatelessWidget {
  const _ActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.onTap,
    this.primary = false,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback onTap;
  final bool primary;

  /// A small label in the corner, such as "SOON".
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final fg = primary ? p.onAccent : p.text;
    const radius = BorderRadius.all(MzRadius.l);
    return Material(
      color: primary ? p.accent : p.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: primary ? BorderSide.none : BorderSide(color: p.text, width: 1.5),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 88),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: primary ? fg.withValues(alpha: 0.12) : p.raised,
                        borderRadius: const BorderRadius.all(MzRadius.s),
                      ),
                      child: Icon(icon, size: MzSize.iconS + 2, color: fg),
                    ),
                    const SizedBox(height: 6),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MzType.body(
                            color: fg,
                            weight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MzType.body(
                            size: 12,
                            color: primary ? fg : p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (badge != null)
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.text,
                      borderRadius: const BorderRadius.all(MzRadius.s),
                    ),
                    child: Text(
                      badge!,
                      style: MzType.body(
                        size: 10,
                        color: p.background,
                        weight: FontWeight.w800,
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

/// A template in the grid: cover, title and where it came from.
class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.library,
    required this.subtitle,
    required this.fresh,
    required this.onUse,
    required this.onMenu,
  });

  final ProjectInfo template;
  final ProjectLibrary library;
  final String subtitle;

  /// Just imported: ringed in orange.
  final bool fresh;
  final VoidCallback onUse;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final t = template;
    return Semantics(
      button: true,
      label: t.title,
      child: GestureDetector(
        key: Key('yourTemplate-${t.id}'),
        onTap: onUse,
        onLongPress: onMenu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: AnimatedContainer(
                duration: MzMotion.of(context, MzMotion.fast),
                foregroundDecoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(MzRadius.l),
                  border: Border.all(
                    color: fresh ? p.accent : Colors.transparent,
                    width: 3,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProjectCover(project: t, library: library),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: IconButton(
                        key: Key('templateMenu-${t.id}'),
                        tooltip: MaterialLocalizations.of(context)
                            .showMenuTooltip,
                        onPressed: onMenu,
                        icon: Container(
                          width: 24,
                          height: 24,
                          decoration: const BoxDecoration(
                            color: MzColors.scrim,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.more_horiz,
                            size: MzSize.iconS,
                            color: MzColors.onImage,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              t.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MzType.body(
                size: 13,
                color: p.text,
                weight: FontWeight.w700,
              ),
            ),
            Row(
              children: [
                Icon(
                  t.templateSource == 'saved'
                      ? Icons.bookmark_outline
                      : Icons.download,
                  size: 13,
                  color: p.textMuted,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(size: 12, color: p.textMuted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
