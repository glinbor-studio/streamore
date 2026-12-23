import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/category_picker.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Small gap below the app bar before the catalog controls.
class TopPad extends StatelessWidget {
  /// Creates the spacer.
  const new({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(height: 8);
}

/// Search box shared by the catalog sections.
class SearchField extends StatefulWidget {
  /// Creates the field.
  const new({
    required this.initialText,
    required this.onChanged,
    required this.hint,
    this.trailing,
    super.key,
  });

  /// Text the field shows; when it changes from outside (for example a
  /// "clear search" button) the field follows it.
  final String initialText;

  /// Called on every keystroke.
  final ValueChanged<String> onChanged;

  /// Placeholder text.
  final String hint;

  /// Optional control shown beside the field, such as the category filter.
  final Widget? trailing;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  /// A remote must be able to leave the field: down always exits to
  /// the content below, and left/right exit at the text edges, while
  /// arrows inside the text keep moving the cursor as usual.
  late final FocusNode _focusNode = FocusNode(onKeyEvent: _onKey);

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final selection = _controller.selection;
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowRight
          when selection.isCollapsed &&
              selection.baseOffset >= _controller.text.length =>
        TraversalDirection.right,
      LogicalKeyboardKey.arrowLeft
          when selection.isCollapsed && selection.baseOffset <= 0 =>
        TraversalDirection.left,
      _ => null,
    };
    if (direction == null) return KeyEventResult.ignored;
    return node.focusInDirection(direction)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  void didUpdateWidget(SearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialText != _controller.text) {
      _controller.text = widget.initialText;
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Escape empties the search and hands the focus back to the page.
  void _leave() {
    if (_controller.text.isNotEmpty) {
      _controller.clear();
      widget.onChanged('');
    }
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// The "x" button: empties the search and keeps the focus where it was.
  void _clear() {
    _controller.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _leave},
        child: Row(
          children: [
            Expanded(child: _field()),
            if (widget.trailing != null) ...[
              const SizedBox(width: 8),
              widget.trailing!,
            ],
          ],
        ),
      ),
    );
  }

  Widget _field() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) => TextFormField(
        controller: _controller,
        focusNode: _focusNode,
        onChanged: widget.onChanged,
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Borrar búsqueda',
                  icon: const Icon(Icons.close),
                  onPressed: _clear,
                ),
          isDense: true,
        ),
      ),
    );
  }
}

/// Category filter button built from domain categories.
class DomainCategoryPicker extends StatelessWidget {
  /// Creates the button.
  const new({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    this.showingAll = false,
    this.onHideCategories,
    super.key,
  });

  /// Categories of the section, in the order to list them.
  final List<MediaCategory> categories;

  /// Selected category id, or null when no category filter is applied.
  final int? selectedId;

  /// Called with the new selection.
  final ValueChanged<int?> onSelected;

  /// Whether the whole catalog is shown as a grid.
  final bool showingAll;

  /// Opens the hide-categories panel from the end of the picker, when
  /// the section supports hiding (Live only for now).
  final VoidCallback? onHideCategories;

  @override
  Widget build(BuildContext context) => CategoryPicker(
    showingAll: showingAll,
    categories: [for (final c in categories) (id: c.id, name: c.name)],
    selectedId: selectedId,
    onSelected: onSelected,
    footerActionLabel: onHideCategories == null
        ? null
        : 'Elegir qué categorías se ven',
    onFooterAction: onHideCategories,
  );
}

/// Poster card of a catalog title: clean title, quality badge and the
/// year (read from the title when the provider gives none) with rating.
PosterCard catalogPosterCard({
  required String title,
  required String? imageUrl,
  required String? year,
  required double? rating,
  required VoidCallback onTap,
  double width = 140,
}) => PosterCard(
  title: cleanTitle(title),
  imageUrl: imageUrl,
  badge: qualityOfTitle(title)?.label,
  subtitle: posterSubtitle(year: year ?? yearInTitle(title), rating: rating),
  width: width,
  onTap: onTap,
);

/// Labels of the copies titled [titles]: their quality, "Estándar" when
/// the title has none, numbered when two copies share a label.
List<String> qualityLabels(List<String> titles) {
  final base = [for (final t in titles) qualityOfTitle(t)?.label ?? 'Estándar'];
  final seen = <String, int>{};
  final labels = <String>[];
  for (final label in base) {
    final n = seen[label] = (seen[label] ?? 0) + 1;
    final shared = base.where((b) => b == label).length > 1;
    labels.add(shared ? '$label $n' : label);
  }
  return labels;
}

/// First year known among [copies], from their data or their titles.
String? copiesYear(Iterable<Movie> copies) =>
    _firstYear([for (final c in copies) (c.title, c.year)]);

/// First year known among series [copies].
String? seriesCopiesYear(Iterable<Series> copies) =>
    _firstYear([for (final c in copies) (c.title, c.year)]);

String? _firstYear(List<(String, String?)> copies) =>
    copies.map((c) => c.$2 ?? yearInTitle(c.$1)).nonNulls.firstOrNull;

/// Row of chips to pick one copy of a title by its quality.
class QualityPicker extends StatelessWidget {
  /// Creates the picker; [labels] and [ids] go in the same order.
  const new({
    required this.labels,
    required this.ids,
    required this.selectedId,
    required this.onSelected,
    super.key,
  });

  /// Chip labels.
  final List<String> labels;

  /// Copy ids, one per label.
  final List<int> ids;

  /// Id of the picked copy.
  final int selectedId;

  /// Called with the id of the copy picked.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      const Text('Calidad', style: TextStyle(color: AppColors.textMuted)),
      for (var i = 0; i < ids.length; i++)
        ChoiceChip(
          key: Key('quality-${ids[i]}'),
          label: Text(labels[i]),
          selected: ids[i] == selectedId,
          onSelected: (_) => onSelected(ids[i]),
        ),
    ],
  );
}

/// Line under a catalog poster: year and rating, when known.
String posterSubtitle({String? year, double? rating}) => [
  if (year != null && year.isNotEmpty) year,
  if (rating != null) '${rating.toStringAsFixed(1)}/10',
].join('  ·  ');

/// Title above a catalog grid: [all] for the whole catalog, the
/// [category] when one is picked, or "Resultados" while [searching].
String catalogGridTitle({
  required String all,
  String? category,
  bool searching = false,
}) => searching ? 'Resultados' : category ?? all;

/// Label of category [id] among [categories], as the chips show it.
String? categoryLabelOf(List<MediaCategory> categories, int? id) {
  final i = categories.indexWhere((c) => c.id == id);
  if (i < 0) return null;
  return categoryLabelsOf([for (final c in categories) c.name])[i];
}

/// Section title over a catalog grid, styled like the row titles.
class CatalogGridTitle extends StatelessWidget {
  /// Creates the title.
  const new(this.text, {super.key});

  /// Text, usually from [catalogGridTitle].
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

/// Widest a channel column may be, from the window [width].
double channelGridExtent(double width) =>
    (width / 6).clamp(220, 320).toDouble();

/// Channel grid whose columns grow with the window.
SliverGridDelegate channelGridDelegateFor(BuildContext context) =>
    SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: channelGridExtent(MediaQuery.sizeOf(context).width),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.25,
    );

/// Placeholder movies used while loading (rendered as skeletons).
List<Movie> placeholderMovies([int count = 8]) => [
  for (var i = 0; i < count; i++)
    Movie(id: -i, title: 'Cargando título', year: '2024'),
];
