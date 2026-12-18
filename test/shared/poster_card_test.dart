import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';

/// The label under the poster, not the title drawn inside the artwork.
Finder _label(String text, FontWeight? weight) => find.byWidgetPredicate(
  (w) => w is Text && w.data == text && w.style?.fontWeight == weight,
);

void main() {
  testWidgets('title and subtitle keep a margin from the focus ring', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Center(
            child: PosterCard(
              title: 'Sintel',
              subtitle: 'Reanudar',
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    final cardLeft = tester.getTopLeft(find.byType(PosterCard)).dx;
    final title = tester.getTopLeft(_label('Sintel', FontWeight.w600)).dx;
    final subtitle = tester.getTopLeft(_label('Reanudar', null)).dx;

    expect(title - cardLeft, greaterThanOrEqualTo(4));
    expect(subtitle - cardLeft, greaterThanOrEqualTo(4));
  });

  for (final (progress, shown) in [(0.4, true), (null, false)]) {
    testWidgets('a resume play mark shows only with progress ($progress)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Center(
              child: PosterCard(
                title: 'Sintel',
                progress: progress,
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const Key('resume-mark')),
        shown ? findsOneWidget : findsNothing,
      );
    });
  }
}
