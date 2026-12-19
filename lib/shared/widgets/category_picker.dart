import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/text_normalizer.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// The category filter: one button beside the search field.
///
/// Without a filter it reads "Categorías"; with one it shows the chosen
/// category and a cross that clears it. Tapping the name opens a panel with
/// every category in a grid and a search box.
class CategoryPicker extends StatelessWidget {
  /// Creates the button.
  const new({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    this.showingAll = false,
    super.key,
  });

  /// Available categories as (id, name), in the order to list them.
  final List<({int id, String name})> categories;

  /// Selected category id, or null when no category filter is applied.
  final int? selectedId;

  /// Called with the new selection; null clears the filter.
  final ValueChanged<int?> onSelected;

  /// Whether the whole catalog is shown as a grid ("Ver todo"): the button
  /// then reads "Todas" and its cross brings the home back.
  final bool showingAll;

  @override
  Widget build(BuildContext context) {
    final labels = categoryLabelsOf([for (final c in categories) c.name]);
    final index = categories.indexWhere((c) => c.id == selectedId);
    final active = index >= 0 || showingAll;
    final radius = BorderRadius.circular(14);

    return Material(
      color: active
          ? AppColors.accent.withValues(alpha: 0.18)
          : AppColors.text.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: active
              ? AppColors.accent
              : AppColors.text.withValues(alpha: 0.12),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 48,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              key: const Key('category-picker'),
              onTap: () => unawaited(_open(context, labels)),
              child: Padding(
                padding: EdgeInsets.fromLTRB(14, 0, active ? 6 : 10, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: Text(
                        index >= 0
                            ? labels[index]
                            : showingAll
                            ? 'Todas'
                            : 'Categorías',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.text,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.expand_more, size: 20),
                  ],
                ),
              ),
            ),
            if (active) ...[
              Container(
                width: 1,
                height: 28,
                color: AppColors.accent.withValues(alpha: 0.4),
              ),
              SizedBox(
                width: 44,
                height: 48,
                child: IconButton(
                  key: const Key('category-clear'),
                  tooltip: 'Quitar categoría',
                  iconSize: 18,
                  icon: const Icon(Icons.close),
                  onPressed: () => onSelected(null),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, List<String> labels) async {
    final picked = await showModalBottomSheet<({int? id})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CategorySheet(
        entries: [
          for (final (i, c) in categories.indexed) (id: c.id, label: labels[i]),
        ],
        selectedId: selectedId,
      ),
    );
    if (picked != null) onSelected(picked.id);
  }
}

class _CategorySheet extends StatefulWidget {
  const new({required this.entries, required this.selectedId});

  final List<({int id, String label})> entries;
  final int? selectedId;

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final needle = TextNormalizer.normalize(_query.trim());
    final shown = needle.isEmpty
        ? widget.entries
        : [
            for (final e in widget.entries)
              if (TextNormalizer.normalize(e.label).contains(needle)) e,
          ];
    final height = MediaQuery.sizeOf(context).height;

    return SizedBox(
      key: const Key('category-sheet'),
      height: height * 0.78,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textMuted.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Categorías',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                key: const Key('category-search'),
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'Buscar categoría',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                  fillColor: AppColors.background,
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 720
                      ? 4
                      : constraints.maxWidth >= 480
                      ? 3
                      : 2;
                  final tiles = [
                    if (needle.isEmpty)
                      _CategoryTile(
                        key: const Key('category-all'),
                        label: 'Todas',
                        selected: widget.selectedId == null,
                        onTap: () => Navigator.of(context).pop((id: null)),
                      ),
                    for (final e in shown)
                      _CategoryTile(
                        key: Key('category-${e.id}'),
                        label: e.label,
                        selected: e.id == widget.selectedId,
                        onTap: () => Navigator.of(context).pop((id: e.id)),
                      ),
                  ];
                  if (tiles.isEmpty) {
                    return const Center(
                      child: Text(
                        'Ninguna categoría coincide.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    );
                  }
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisExtent: 52,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: tiles.length,
                    itemBuilder: (_, i) => tiles[i],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const new({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.accent.withValues(alpha: 0.18)
          : AppColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? AppColors.accent
              : AppColors.text.withValues(alpha: 0.08),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (selected)
                const Icon(Icons.check, size: 18, color: AppColors.accent),
            ],
          ),
        ),
      ),
    );
  }
}
