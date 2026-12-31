import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/focus_visibility.dart';

/// The label under the poster, not the title drawn inside the artwork.
Finder _label(String text, FontWeight? weight) => find.byWidgetPredicate(
  (w) => w is Text && w.data == text && w.style?.fontWeight == weight,
);

void main() {
  // Phones have narrow posters: a wider margin there cuts the titles.
  for (final (device, television, margin) in [
    ('a television', true, 8.0),
    ('other devices', false, 4.0),
  ]) {
    testWidgets('margin between the texts and the focus ring on $device', (
      tester,
    ) async {
      await tester.pumpWidget(
        FocusVisibility(
          televisionLoader: () async => television,
          builder: (context, ringVisible) => MaterialApp(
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
        ),
      );
      await tester.pumpAndSettle();

      final cardLeft = tester.getTopLeft(find.byType(PosterCard)).dx;
      final title = tester.getTopLeft(_label('Sintel', FontWeight.w600)).dx;
      final subtitle = tester.getTopLeft(_label('Reanudar', null)).dx;

      expect(title - cardLeft, margin);
      expect(subtitle - cardLeft, margin);
    });
  }

  testWidgets('no play mark on a resume poster, only the progress bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Center(
            child: PosterCard(title: 'Sintel', progress: 0.4, onTap: () {}),
          ),
        ),
      ),
    );

    // The whole card resumes playback, so no play button is drawn.
    expect(find.byKey(const Key('resume-mark')), findsNothing);
    expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });
}
