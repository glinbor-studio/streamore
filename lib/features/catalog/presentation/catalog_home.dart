import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// One home row of a catalog section, with "Ver todo" on its title line.
class ShelfRow<T> extends StatelessWidget {
  /// Creates the row.
  const new({
    required this.shelf,
    required this.card,
    required this.onSeeAll,
    super.key,
  });

  /// Title, category and titles of the row.
  final CatalogShelf<T> shelf;

  /// Builds the card of one title at the given width.
  final Widget Function(CopyGroup<T> group, double width) card;

  /// Opens everything the row previews.
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) => PosterRow(
    title: shelf.title,
    itemCount: shelf.items.length,
    itemBuilder: (_, i, width) => card(shelf.items[i], width),
    trailingAtEnd: true,
    trailing: TextButton(
      clipBehavior: Clip.none,
      key: Key(
        shelf.categoryId == null
            ? 'see-all-recent'
            : 'see-all-${shelf.categoryId}',
      ),
      onPressed: onSeeAll,
      child: const Text('Ver todo'),
    ),
  );
}
