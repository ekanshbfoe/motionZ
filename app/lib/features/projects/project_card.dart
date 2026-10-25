import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'formats.dart';
import 'library.dart';
import 'time_ago.dart';

/// The project's cover: its engine-rendered thumbnail, or a frame of its shape while there is
/// none.
class ProjectCover extends StatelessWidget {
  const ProjectCover({
    super.key,
    required this.project,
    required this.library,
    this.radius = 16,
    this.chips = true,
  });

  final ProjectInfo project;
  final ProjectLibrary library;
  final double radius;

  /// Shows the aspect and duration chips.
  final bool chips;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final pr = project;
    Widget chip(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: MzColors.scrim,
        borderRadius: const BorderRadius.all(Radius.circular(6)),
      ),
      child: Text(
        t,
        style: MzType.body(
          size: 10,
          color: MzColors.onImage,
          weight: FontWeight.w800,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.all(Radius.circular(radius)),
      child: ColoredBox(
        color: p.raised,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FutureBuilder<String?>(
              future: library.thumbnail(pr),
              builder: (context, snap) => snap.data == null
                  ? Center(
                      child: AspectRatio(
                        aspectRatio: pr.width / pr.height,
                        child: Container(
                          margin: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            border: Border.all(color: p.line, width: 2),
                            borderRadius: const BorderRadius.all(
                              Radius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    )
                  : Image.file(
                      File(snap.data!),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    ),
            ),
            if (chips) ...[
              Positioned(
                left: 8,
                top: 8,
                child: chip(aspectLabel(pr.width, pr.height)),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: chip(durationLabel(pr.durationMs)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A flat project card: cover, title, when it was last touched and (optionally) its group. The
/// cover takes whatever height the text leaves, so big fonts shrink it instead of overflowing.
class ProjectCard extends StatelessWidget {
  const ProjectCard({
    super.key,
    required this.project,
    required this.library,
    required this.onOpen,
    required this.onMenu,
    this.showGroup = true,
  });

  final ProjectInfo project;
  final ProjectLibrary library;
  final VoidCallback onOpen;
  final VoidCallback onMenu;
  final bool showGroup;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final group = showGroup ? library.groupOf(project) : null;
    return Semantics(
      button: true,
      label: project.title,
      child: GestureDetector(
        key: Key('project-${project.id}'),
        onTap: onOpen,
        onLongPress: onMenu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProjectCover(project: project, library: library),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: IconButton(
                      key: Key('menu-${project.id}'),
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
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    project.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 13,
                      color: p.text,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            Text.rich(
              TextSpan(
                children: [
                  if (project.kind == 'template') ...[
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(
                        Icons.bookmark,
                        key: Key('templateTag-${project.id}'),
                        size: 13,
                        color: p.accent,
                      ),
                    ),
                    TextSpan(text: ' ${context.l10n.templateTag} · '),
                  ],
                  TextSpan(
                    text: timeAgo(
                      context.l10n,
                      ProjectLibrary.lastTouched(project),
                    ),
                  ),
                  if (group != null) ...[
                    const TextSpan(text: ' · '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(Icons.folder, size: 13, color: p.textMuted),
                    ),
                    TextSpan(text: ' ${group.name}'),
                  ],
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MzType.body(size: 12, color: p.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
