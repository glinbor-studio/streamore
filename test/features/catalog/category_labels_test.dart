import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/shared/widgets/layout.dart';

void main() {
  test('a category selects on the first pick and clears on the second', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(movieQueryProvider.notifier);

    expect(container.read(movieQueryProvider).categoryId, isNull);
    notifier.selectCategory(3);
    expect(container.read(movieQueryProvider).categoryId, 3);
    notifier.selectCategory(3);
    expect(container.read(movieQueryProvider).categoryId, isNull);
  });

  test('clearing the category leaves the whole-catalog grid', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(movieQueryProvider.notifier)
      ..browseAll()
      ..selectCategory(null);

    expect(container.read(movieQueryProvider).isEmpty, isTrue);
  });

  group('categoryLabel', () {
    test('turns provider ALL CAPS into title case', () {
      expect(categoryLabel('CINE ACCIÓN-AVENTURA'), 'Cine Acción-Aventura');
      expect(categoryLabel('DEPORTES ESPAÑA'), 'Deportes España');
    });

    test('keeps small words lowercase and acronyms uppercase', () {
      expect(
        categoryLabel('SERIES ACCIÓN Y AVENTURA'),
        'Series Acción y Aventura',
      );
      expect(categoryLabel('NFL FÚTBOL AMERICANO'), 'NFL Fútbol Americano');
      expect(categoryLabel('F1 FORMULA 1'), 'F1 Formula 1');
    });

    test('leaves names that are already cased untouched', () {
      expect(categoryLabel('Películas'), 'Películas');
      expect(categoryLabel('Action'), 'Action');
    });
  });
}
