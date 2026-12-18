import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/media.dart';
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
    super.key,
  });

  /// Text the field shows; when it changes from outside (for example a
  /// "clear search" button) the field follows it.
  final String initialText;

  /// Called on every keystroke.
  final ValueChanged<String> onChanged;

  /// Placeholder text.
  final String hint;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void didUpdateWidget(SearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialText != _controller.text) {
      _controller.text = widget.initialText;
    }
  }

  @override
  void dispose() {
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
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (context, value, _) => TextFormField(
            controller: _controller,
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
        ),
      ),
    );
  }
}

/// Category chips built from domain categories.
class DomainCategoryChips extends StatelessWidget {
  /// Creates the chips.
  const new({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    super.key,
  });

  /// Categories of the section.
  final List<MediaCategory> categories;

  /// Selected category id, or null when no category filter is applied.
  final int? selectedId;

  /// Called with the new selection.
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) => CategoryChips(
    categories: [for (final c in categories) (id: c.id, name: c.name)],
    selectedId: selectedId,
    onSelected: onSelected,
  );
}

/// Line under a catalog poster: year and rating, when known.
String posterSubtitle({String? year, double? rating}) => [
  if (year != null && year.isNotEmpty) year,
  if (rating != null) '${rating.toStringAsFixed(1)}/10',
].join('  ·  ');

/// Title above a catalog grid: [all] for the whole catalog, the
/// [category] when one is picked, "Resultados" while [searching], each
/// followed by the [count] of titles.
String catalogGridTitle({
  required String all,
  required int count,
  String? category,
  bool searching = false,
}) {
  final label = searching ? 'Resultados' : category ?? all;
  return '$label · ${_thousands(count)}';
}

/// [n] with dots between thousands, as written in Spanish (1.234).
String _thousands(int n) {
  final digits = '$n';
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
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
