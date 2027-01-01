import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/shared/text_normalizer.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/directional_text_field.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';
import 'package:streamora/shared/widgets/layout.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';

/// Opens the «Elegir qué categorías se ven» panel over Live: one switch per
/// category in [categories] (every category, hidden ones included,
/// in picker order), a search box and «Mostrar todas».
///
/// [onVisibilityChanged] runs after each toggle, so the screen can
/// drop a selection that just got hidden.
Future<void> showHideLiveCategoriesSheet(
  BuildContext context, {
  required List<MediaCategory> categories,
  void Function(int categoryId, {required bool visible})? onVisibilityChanged,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _HideLiveCategoriesSheet(
    categories: categories,
    onVisibilityChanged: onVisibilityChanged,
  ),
);

class _HideLiveCategoriesSheet extends ConsumerStatefulWidget {
  const new({required this.categories, this.onVisibilityChanged});

  final List<MediaCategory> categories;
  final void Function(int categoryId, {required bool visible})?
  onVisibilityChanged;

  @override
  ConsumerState<_HideLiveCategoriesSheet> createState() =>
      _HideLiveCategoriesSheetState();
}

class _HideLiveCategoriesSheetState
    extends ConsumerState<_HideLiveCategoriesSheet> {
  String _query = '';
  final _searchController = TextEditingController();
  late final FocusNode _searchFocus = directionalTextFocusNode(
    _searchController,
  );

  @override
  void dispose() {
    _searchFocus.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hidden = ref.watch(hiddenLiveCategoriesProvider).value;
    final notifier = ref.read(hiddenLiveCategoriesProvider.notifier);
    final labels = categoryLabelsOf([
      for (final c in widget.categories) c.name,
    ]);
    final needle = TextNormalizer.normalize(_query.trim());
    final shown = [
      for (final (i, category) in widget.categories.indexed)
        if (needle.isEmpty ||
            TextNormalizer.normalize(labels[i]).contains(needle))
          (category: category, label: labels[i]),
    ];
    final height = MediaQuery.sizeOf(context).height;

    void toggle(int id, {required bool visible}) {
      unawaited(notifier.setVisible(id, visible: visible));
      widget.onVisibilityChanged?.call(id, visible: visible);
    }

    return SizedBox(
      key: const Key('hide-categories-sheet'),
      height: height * 0.78,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SelectorSheetHeader(title: 'Elegir qué categorías se ven'),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Desactiva las que no usas. Nada se borra del proveedor.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                key: const Key('hide-category-search'),
                controller: _searchController,
                focusNode: _searchFocus,
                onChanged: (v) => setState(() => _query = v),
                textAlignVertical: TextAlignVertical.center,
                decoration: const InputDecoration(
                  hintText: 'Buscar categoría',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                  fillColor: AppColors.background,
                ),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const Center(
                      child: Text(
                        'Ninguna categoría coincide.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                      itemCount: shown.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final category = shown[i].category;
                        final visible =
                            !(hidden?.isHidden(category.id) ?? false);
                        return _CategorySwitchTile(
                          autofocus: i == 0,
                          key: Key('hide-category-${category.id}'),
                          label: shown[i].label,
                          visible: visible,
                          onChanged: (value) =>
                              toggle(category.id, visible: value),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  FilledButton(
                    key: const Key('hide-categories-show-all'),
                    onPressed: (hidden?.isEmpty ?? true)
                        ? null
                        : () => unawaited(notifier.showAll()),
                    child: const Text('Mostrar todas'),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'Favoritos y búsqueda siguen encontrándolos',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One category row of the panel, drawn like a [SelectorTile] with a
/// switch instead of the check: blue and on when the category shows,
/// dimmed and off when it is hidden.
class _CategorySwitchTile extends StatelessWidget {
  const new({
    required this.label,
    required this.visible,
    required this.onChanged,
    this.autofocus = false,
    super.key,
  });

  final bool autofocus;
  final String label;
  final bool visible;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return FocusRing(
      borderRadius: AppRadii.medium,
      child: Material(
        color: AppColors.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.medium),
          side: BorderSide(color: AppColors.text.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          autofocus: autofocus,
          onTap: () => onChanged(!visible),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: visible ? AppColors.text : AppColors.textMuted,
                      fontWeight: visible ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                Switch(
                  value: visible,
                  onChanged: onChanged,
                  activeTrackColor: AppColors.accent,
                  activeThumbColor: Colors.white,
                  inactiveTrackColor: AppColors.background,
                  inactiveThumbColor: Colors.white,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
