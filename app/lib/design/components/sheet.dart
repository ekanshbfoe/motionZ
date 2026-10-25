import 'package:flutter/material.dart';

import '../tokens.dart';
import 'controls.dart';
import 'pills.dart';

/// A pill-shaped search field. `focused` draws the orange outline of an active search.
class MzSearchField extends StatelessWidget {
  const MzSearchField({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onTap,
    this.autofocus = false,
    this.readOnly = false,
    this.focusNode,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  /// For a field that only opens a search screen.
  final VoidCallback? onTap;
  final bool autofocus;
  final bool readOnly;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      readOnly: readOnly,
      onTap: onTap,
      onChanged: onChanged,
      cursorColor: p.accent,
      style: MzType.body(color: p.text, weight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: MzType.body(color: p.textMuted),
        prefixIcon: Icon(Icons.search, size: MzSize.iconM, color: p.textMuted),
        filled: true,
        fillColor: p.card,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(MzRadius.pill),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(MzRadius.pill),
          borderSide: BorderSide(color: p.accent, width: 2),
        ),
      ),
    );
  }
}

/// A scrolling row of category pills.
class MzCategoryTabs extends StatelessWidget {
  const MzCategoryTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: mzMinTouch,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: labels.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => MzChip(
        key: Key('tab-${labels[i]}'),
        label: labels[i],
        selected: i == selected,
        onTap: () => onSelected(i),
      ),
    ),
  );
}

/// The one sheet every picker uses (P15): a handle, a big title with ✕ (or ← back), optional
/// search and category pills, a scrolling body and an optional sticky footer. Drag up for full
/// height, down to close.
class MzSheet extends StatelessWidget {
  const MzSheet({
    super.key,
    required this.title,
    required this.body,
    this.scrollController,
    this.search,
    this.tabs,
    this.footer,
    this.actions = const [],
    this.onBack,
  });

  final String title;

  /// The scrolling content; it should use [scrollController] so dragging it resizes the sheet.
  final Widget body;
  final ScrollController? scrollController;
  final Widget? search;
  final Widget? tabs;
  final Widget? footer;

  /// Buttons left of ✕ (an orange Add, a Filled/Outline switch).
  final List<Widget> actions;

  /// Shows ← instead of starting with the title (a list inside a category).
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: MzRadius.xxl),
        side: BorderSide(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            decoration: BoxDecoration(
              color: p.line,
              borderRadius: const BorderRadius.all(MzRadius.pill),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(onBack == null ? 16 : 4, 0, 4, 4),
            child: Row(
              children: [
                if (onBack != null)
                  IconButton(
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onPressed: onBack,
                    icon: Icon(Icons.arrow_back, color: p.text),
                  ),
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: MzType.display(18, color: p.text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ...actions,
                MzIconButton(
                  icon: Icons.close,
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  size: MzSize.compact,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
          if (search != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: search,
            ),
          if (tabs != null)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: tabs),
          Expanded(child: body),
          if (footer != null)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [p.surface.withValues(alpha: 0), p.surface],
                  stops: const [0, 0.25],
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: footer,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens an [MzSheet] built by `builder` at `initial` of the screen height; it can be dragged
/// between `min` (closing below it) and `max`.
Future<T?> showMzSheet<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, ScrollController scroll)
  builder,
  double initial = 0.6,
  double min = 0.3,
  double max = 0.95,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  backgroundColor: Colors.transparent,
  // The keyboard takes the bottom of the screen: the sheet sits above it, so a focused field
  // and the footer's button stay visible.
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: DraggableScrollableSheet(
      expand: false,
      initialChildSize: initial,
      minChildSize: min,
      maxChildSize: max,
      builder: builder,
    ),
  ),
);
