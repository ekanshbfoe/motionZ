import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../home/home_tab.dart';
import '../projects/formats.dart';
import '../projects/project_actions.dart';
import '../projects/project_card.dart';
import '../shell/app_shell.dart';
import '../projects/create_flow.dart' show reportFailure;
import 'your_templates_page.dart';

/// The Templates tab: a strip of Your templates (ADR-0022) over every starter project, the
/// starters bigger than Home's quick-start squares.
class TemplatesTab extends StatelessWidget {
  const TemplatesTab({super.key});

  /// How many of Your templates the strip shows; View all has the rest.
  static const stripLength = 8;

  Future<void> _start(BuildContext context, StarterInfo s) {
    final shell = ShellScope.of(context);
    return reportFailure(context, () async {
      final id = await shell.library.backend.createStarter(s.id);
      await shell.library.refresh();
      await shell.openEditor(id);
    });
  }

  Future<void> _use(BuildContext context, ProjectInfo t) {
    final shell = ShellScope.of(context);
    return reportFailure(context, () async {
      final id = await shell.library.useTemplate(t);
      await shell.openEditor(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final library = ShellScope.of(context).library;
    final starters = library.backend.starters();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) {
            final mine = library.templates.take(stripLength).toList();
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: PageTitle(l.navTemplates)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      l.templatesHint,
                      style: MzType.body(size: 12, color: p.textMuted),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SectionHeader(
                    title: l.yourTemplates,
                    action: l.viewAll,
                    actionKey: const Key('templatesViewAll'),
                    onAction: () => openYourTemplates(context),
                  ),
                ),
                SliverToBoxAdapter(
                  child: mine.isEmpty
                      ? const _NoTemplatesCard()
                      : SizedBox(
                          height: 152,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: mine.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, i) => _TemplateTile(
                              template: mine[i],
                              onTap: () => _use(context, mine[i]),
                            ),
                          ),
                        ),
                ),
                SliverToBoxAdapter(child: MzSectionLabel(l.starters)),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 1.1,
                        ),
                    itemCount: starters.length,
                    itemBuilder: (context, i) => _StarterCard(
                      starter: starters[i],
                      onTap: () => _start(context, starters[i]),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: MediaQuery.paddingOf(context).bottom + 24,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One of Your templates in the strip: its cover and title. Tapping starts a project from it.
class _TemplateTile extends StatelessWidget {
  const _TemplateTile({required this.template, required this.onTap});

  final ProjectInfo template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final t = template;
    return Semantics(
      button: true,
      label: t.title,
      child: GestureDetector(
        key: Key('tabTemplate-${t.id}'),
        onTap: onTap,
        child: SizedBox(
          width: 104,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ProjectCover(
                  project: t,
                  library: ShellScope.of(context).library,
                  radius: 12,
                  chips: false,
                ),
              ),
              const SizedBox(height: 4),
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
                      t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MzType.body(
                        size: 12,
                        color: p.text,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown while Your templates is empty: one compact row that opens the library to import.
class _NoTemplatesCard extends StatelessWidget {
  const _NoTemplatesCard();

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    const radius = BorderRadius.all(MzRadius.l);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: p.line, width: 1.5),
        ),
        child: InkWell(
          key: const Key('templatesEmptyImport'),
          borderRadius: radius,
          onTap: () => openYourTemplates(context),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: const BorderRadius.all(MzRadius.m),
                  ),
                  child: Icon(
                    Icons.file_open_outlined,
                    size: MzSize.iconM,
                    color: p.onAccent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.importMzp,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MzType.body(
                          color: p.text,
                          weight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        l.templatesTabEmptyHint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: MzType.body(size: 12, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  size: MzSize.iconM,
                  color: p.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A starter project: its frame shape, name, aspect and resolution.
class _StarterCard extends StatelessWidget {
  const _StarterCard({required this.starter, required this.onTap});

  final StarterInfo starter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final s = starter;
    return Material(
      color: p.card,
      borderRadius: const BorderRadius.all(MzRadius.l),
      child: InkWell(
        key: Key('template-${s.id}'),
        borderRadius: const BorderRadius.all(MzRadius.l),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Center(
                  child: FrameShape(width: s.width, height: s.height, box: 48),
                ),
              ),
              Text(
                starterTitle(context.l10n, s),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MzType.title(size: 14, color: p.text),
              ),
              Text(
                '${aspectLabel(s.width, s.height)} · '
                '${resolutionLabel(s.width, s.height)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MzType.body(size: 12, color: p.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
