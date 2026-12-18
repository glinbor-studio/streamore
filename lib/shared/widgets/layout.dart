import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';

/// Space kept at the end of scrollables so the floating bar never hides
/// the last row.
const shellBottomPadding = 100.0;

/// Width from which the desktop layout (navigation rail) is used.
const desktopBreakpoint = 600.0;

/// Width from which the navigation rail shows labels beside its icons.
const railExtendedBreakpoint = 840.0;

/// Gap between poster columns, in grids and rows alike.
const posterSpacing = 12.0;

/// Side padding of poster grids and rows.
const posterSidePadding = 16.0;

/// Width over height of a poster card: the 2:3 poster plus title and
/// subtitle lines.
const posterCardAspectRatio = 0.52;

/// Widest a poster column may be for a content area [width] wide.
double posterGridExtent(double width) => (width / 7).clamp(170, 260).toDouble();

/// Width of each poster card in a grid (or row) laid out in a content area
/// [width] wide, with the same rule as [posterGridDelegate].
double posterCardWidth(double width) {
  final usable = width - 2 * posterSidePadding;
  final extent = posterGridExtent(width);
  final columns = (usable / (extent + posterSpacing)).ceil().clamp(1, 1000);
  return (usable - posterSpacing * (columns - 1)) / columns;
}

/// Poster grid for a content area [width] wide (about 7 columns at most).
SliverGridDelegate posterGridDelegate(double width) =>
    SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: posterGridExtent(width),
      mainAxisSpacing: 16,
      crossAxisSpacing: posterSpacing,
      childAspectRatio: posterCardAspectRatio,
    );

/// Sliver grid of poster cards sized from the width it is actually given
/// (the content area beside the navigation rail, not the whole window).
class PosterGrid extends StatelessWidget {
  /// Creates a grid of [itemCount] cards built lazily.
  const new({
    required this.itemCount,
    required this.itemBuilder,
    this.top = 16,
    super.key,
  });

  /// Number of cards.
  final int itemCount;

  /// Builds card `index`.
  final NullableIndexedWidgetBuilder itemBuilder;

  /// Space above the first row.
  final double top;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) => SliverPadding(
      padding: EdgeInsets.fromLTRB(
        posterSidePadding,
        top,
        posterSidePadding,
        shellBottomPadding,
      ),
      sliver: SliverGrid.builder(
        gridDelegate: posterGridDelegate(constraints.crossAxisExtent),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      ),
    ),
  );
}

/// Section title followed by a horizontally scrolling row of cards.
class SectionRow extends StatelessWidget {
  /// Creates a row of `itemCount` items built lazily.
  const new({
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    this.height = 270,
    this.trailing,
    this.trailingAtEnd = false,
    super.key,
  });

  /// Row title.
  final String title;

  /// Optional widget on the title line, after the title (a credit, a link).
  final Widget? trailing;

  /// Puts [trailing] at the end of the line instead of next to the title.
  final bool trailingAtEnd;

  /// Number of items.
  final int itemCount;

  /// Builds item `index`.
  final Widget Function(BuildContext context, int index) itemBuilder;

  /// Row height (must fit the tallest item).
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Row(
            children: [
              Flexible(
                fit: trailingAtEnd ? FlexFit.tight : FlexFit.loose,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: itemCount,
            scrollCacheExtent: const ScrollCacheExtent.pixels(600),
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: itemBuilder,
          ),
        ),
      ],
    );
  }
}

/// [SectionRow] of poster cards as wide as the cards of a poster grid in the
/// same space, so rows and grid line up.
class PosterRow extends StatelessWidget {
  /// Creates a row of [itemCount] cards; [itemBuilder] gets the card width.
  const new({
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    this.trailing,
    this.trailingAtEnd = false,
    super.key,
  });

  /// Row title.
  final String title;

  /// Optional widget on the title line.
  final Widget? trailing;

  /// Puts [trailing] at the end of the title line.
  final bool trailingAtEnd;

  /// Number of cards.
  final int itemCount;

  /// Builds card `index` at `width`.
  final Widget Function(BuildContext context, int index, double width)
  itemBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = posterCardWidth(constraints.maxWidth);
      return SectionRow(
        title: title,
        trailing: trailing,
        trailingAtEnd: trailingAtEnd,
        height: width / posterCardAspectRatio,
        itemCount: itemCount,
        itemBuilder: (context, i) => itemBuilder(context, i, width),
      );
    },
  );
}

const _smallWords = {
  'a',
  'al',
  'con',
  'de',
  'del',
  'e',
  'el',
  'en',
  'la',
  'las',
  'los',
  'o',
  'para',
  'por',
  'sin',
  'u',
  'un',
  'una',
  'y',
};

String _titleWord(String word, {required bool first}) {
  final lower = word.toLowerCase();
  if (!first && _smallWords.contains(lower)) return lower;
  final letters = word.replaceAll(RegExp('[^A-Za-zÁÉÍÓÚÜÑáéíóúüñ]'), '');
  final hasDigit = RegExp('[0-9]').hasMatch(word);
  // Short all-caps words (NFL, TV) and codes with digits (F1) are acronyms.
  if (letters.length <= 3 && (letters.length >= 2 || hasDigit)) return word;
  return lower.isEmpty ? lower : lower[0].toUpperCase() + lower.substring(1);
}

/// Readable text for a category name.
///
/// Providers send names in ALL CAPS; those become title case ("Cine
/// Acción-Aventura") while names that are already cased stay as they are.
String categoryLabel(String name) {
  if (name != name.toUpperCase() || name == name.toLowerCase()) return name;
  var first = true;
  return name
      .split(' ')
      .map((word) {
        final parts = word.split('-');
        final out = [
          for (final part in parts)
            _titleWord(part, first: first && part == parts.first),
        ].join('-');
        if (word.isNotEmpty) first = false;
        return out;
      })
      .join(' ');
}

/// Readable labels for a section's category [names]: [categoryLabel],
/// minus a first word most of them share ("Cine Acción" → "Acción"), since
/// the section already says it.
List<String> categoryLabelsOf(List<String> names) {
  final labels = [for (final n in names) categoryLabel(n)];
  if (labels.length < 2) return labels;
  final firsts = <String, int>{};
  for (final l in labels) {
    final space = l.indexOf(' ');
    if (space > 0) {
      final word = l.substring(0, space);
      firsts[word] = (firsts[word] ?? 0) + 1;
    }
  }
  final common = firsts.entries
      .where((e) => e.value >= labels.length * 0.7)
      .map((e) => e.key)
      .firstOrNull;
  if (common == null) return labels;
  final prefix = '$common ';
  return [
    for (final l in labels)
      if (l.startsWith(prefix)) l.substring(prefix.length) else l,
  ];
}

/// Horizontal category filter chips, starting with an "all" chip.
class CategoryChips extends StatelessWidget {
  /// Creates the chips.
  const new({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    super.key,
  });

  /// Available categories as (id, name).
  final List<({int id, String name})> categories;

  /// Selected category id, or null when no category filter is applied.
  final int? selectedId;

  /// Called with the new selection.
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    // "Todos" is not a category: it clears the filter, so it stays pinned on
    // the left with its own icon while the categories scroll next to it.
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: ChoiceChip(
              avatar: const Icon(Icons.apps, size: 18),
              label: const Text('Todos'),
              selected: selectedId == null,
              onSelected: (_) => onSelected(null),
              showCheckmark: false,
            ),
          ),
          const VerticalDivider(width: 1, indent: 8, endIndent: 8),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(left: 8, right: 16),
              children: [
                for (final (i, label) in categoryLabelsOf([
                  for (final c in categories) c.name,
                ]).indexed)
                  _chip(
                    label,
                    selectedId == categories[i].id,
                    () => onSelected(categories[i].id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
    ),
  );
}

/// Large featured banner with a dark gradient and call-to-action buttons.
class HeroBanner extends StatelessWidget {
  /// Creates the banner.
  const new({
    required this.title,
    required this.onPlay,
    required this.onInfo,
    this.imageUrl,
    this.meta,
    this.plot,
    this.height = 380,
    super.key,
  });

  /// Featured title.
  final String title;

  /// Background image, if any.
  final String? imageUrl;

  /// Line such as "2024 · 8.4 · Sci-Fi".
  final String? meta;

  /// Short synopsis.
  final String? plot;

  /// Banner height.
  final double height;

  /// Play button action.
  final VoidCallback onPlay;

  /// More-info button action.
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Artwork(title: title, imageUrl: imageUrl, showTitle: false),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x00000000),
                  AppColors.background,
                ],
                stops: [0, 0.35, 1],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.displaySmall
                        ?.copyWith(fontWeight: FontWeight.w900),
                  ),
                  if (meta != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      meta!,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ],
                  if (plot != null) ...[
                    const SizedBox(height: 8),
                    Text(plot!, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: onPlay,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Reproducir'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onInfo,
                        icon: const Icon(Icons.info_outline),
                        label: const Text('Más información'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Centered error message with a retry button.
class ErrorView extends StatelessWidget {
  /// Creates the view.
  const new({required this.message, required this.onRetry, super.key});

  /// What went wrong, in plain language.
  final String message;

  /// Retry action.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}

/// Centered "nothing here" message.
class EmptyView extends StatelessWidget {
  /// Creates the view. With [actionLabel] and [onAction] it offers a way out.
  const new({
    required this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.actions = const [],
    super.key,
  });

  /// Explanation shown to the user.
  final String message;

  /// Optional icon above the message.
  final IconData? icon;

  /// Text of the optional action button.
  final String? actionLabel;

  /// Called when the action button is pressed.
  final VoidCallback? onAction;

  /// Extra buttons shown next to the main action (several ways forward).
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 40, color: AppColors.textMuted),
              const SizedBox(height: 12),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            if (label != null && onAction != null) ...[
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton(onPressed: onAction, child: Text(label)),
                  ...actions,
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
