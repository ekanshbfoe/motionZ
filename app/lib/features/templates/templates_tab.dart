import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../home/home_tab.dart';
import '../projects/formats.dart';
import '../projects/project_actions.dart';
import '../shell/app_shell.dart';

/// The Templates tab: every starter project, bigger than Home's quick-start squares.
class TemplatesTab extends StatelessWidget {
  const TemplatesTab({super.key});

  Future<void> _start(BuildContext context, StarterInfo s) async {
    final shell = ShellScope.of(context);
    final id = await shell.library.backend.createStarter(s.id);
    await shell.library.refresh();
    await shell.openEditor(id);
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final starters = ShellScope.of(context).library.backend.starters();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: PageTitle(l.navTemplates)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  l.templatesHint,
                  style: MzType.body(size: 12, color: p.textMuted),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.1,
                ),
                itemCount: starters.length,
                itemBuilder: (context, i) {
                  final s = starters[i];
                  return Material(
                    color: p.card,
                    borderRadius: const BorderRadius.all(MzRadius.l),
                    child: InkWell(
                      key: Key('template-${s.id}'),
                      borderRadius: const BorderRadius.all(MzRadius.l),
                      onTap: () => _start(context, s),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Center(
                                child: FrameShape(
                                  width: s.width,
                                  height: s.height,
                                  box: 48,
                                ),
                              ),
                            ),
                            Text(
                              s.title,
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
                },
              ),
            ),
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
}
