import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/cards.dart';

Widget _card({required EpisodeStatus status, double? progress}) => MaterialApp(
  home: Scaffold(
    body: EpisodeCard(
      number: 3,
      title: 'Episode three',
      plot: 'Secret plot twist',
      status: status,
      progress: progress,
      onToggleWatched: () {},
      onTap: () {},
    ),
  ),
);

void main() {
  testWidgets('unwatched episode hides still and synopsis', (tester) async {
    await tester.pumpWidget(_card(status: EpisodeStatus.unwatched));

    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.text('Secret plot twist'), findsNothing);
    expect(find.text('Sinopsis oculta para evitar spoilers'), findsOneWidget);
    expect(find.text('No visto'), findsNothing);
    expect(find.text('En progreso'), findsNothing);
    expect(find.text('Visto'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('unwatched synopsis is revealed without playing', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpisodeCard(
            number: 3,
            title: 'Episode three',
            plot: 'Secret plot twist',
            onTap: () => taps++,
          ),
        ),
      ),
    );

    final reveal = find.byKey(const Key('episode-reveal-3'));
    expect(find.text('Mostrar sinopsis'), findsOneWidget);
    expect(tester.getSize(reveal).height, greaterThanOrEqualTo(48));

    await tester.tap(reveal);
    await tester.pump();
    expect(find.text('Secret plot twist'), findsOneWidget);
    expect(find.text('Sinopsis oculta para evitar spoilers'), findsNothing);
    expect(find.text('Ocultar sinopsis'), findsOneWidget);
    expect(taps, 0);

    await tester.tap(reveal);
    await tester.pump();
    expect(find.text('Secret plot twist'), findsNothing);
    expect(find.text('Mostrar sinopsis'), findsOneWidget);
    expect(taps, 0);
  });

  testWidgets('a revealed synopsis spans the full card width below the still', (
    tester,
  ) async {
    final plot = List.filled(20, 'Secret plot twist').join(' ');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpisodeCard(
            number: 3,
            title: 'Episode three',
            plot: plot,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('episode-reveal-3')));
    await tester.pump();

    final card = tester.getRect(find.byType(Card));
    final text = tester.getRect(find.text(plot));
    final still = tester.getRect(find.byType(Artwork));
    expect(text.top, greaterThanOrEqualTo(still.bottom + 8));
    expect(text.left - card.left, lessThan(24));
    expect(text.width, greaterThan(card.width - 48));
  });

  testWidgets('the reveal button fits a narrow phone card', (tester) async {
    tester.view
      ..physicalSize = const Size(412 * 2.625, 892 * 2.625)
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_card(status: EpisodeStatus.unwatched));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('episode-reveal-3')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Ocultar sinopsis'), findsOneWidget);
  });

  testWidgets('the reveal button shows a chevron that follows its state', (
    tester,
  ) async {
    await tester.pumpWidget(_card(status: EpisodeStatus.unwatched));
    final reveal = find.byKey(const Key('episode-reveal-3'));
    Finder chevron(IconData icon) =>
        find.descendant(of: reveal, matching: find.byIcon(icon));

    expect(chevron(Icons.expand_more), findsOneWidget);
    expect(chevron(Icons.expand_less), findsNothing);

    await tester.tap(reveal);
    await tester.pump();
    expect(chevron(Icons.expand_less), findsOneWidget);
    expect(chevron(Icons.expand_more), findsNothing);
  });

  testWidgets('every episode with a synopsis can reveal it in full', (
    tester,
  ) async {
    for (final status in [EpisodeStatus.watching, EpisodeStatus.watched]) {
      await tester.pumpWidget(_card(status: status, progress: 0.4));
      final reveal = find.byKey(const Key('episode-reveal-3'));
      expect(reveal, findsOneWidget, reason: '$status');
      expect(find.text('Mostrar sinopsis'), findsOneWidget);

      await tester.tap(reveal);
      await tester.pump();
      // The preview line is replaced by the full text under the still.
      expect(find.text('Secret plot twist'), findsOneWidget);
      expect(find.text('Ocultar sinopsis'), findsOneWidget);
      expect(find.byType(ImageFiltered), findsNothing);

      await tester.tap(reveal);
      await tester.pump();
      expect(find.text('Mostrar sinopsis'), findsOneWidget);
    }
  });

  testWidgets('a long synopsis of a watched episode is shown in full', (
    tester,
  ) async {
    final plot = List.filled(20, 'Secret plot twist').join(' ');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpisodeCard(
            number: 3,
            title: 'Episode three',
            plot: plot,
            status: EpisodeStatus.watched,
            onTap: () {},
          ),
        ),
      ),
    );
    final preview = tester.getSize(find.text(plot)).height;

    await tester.tap(find.byKey(const Key('episode-reveal-3')));
    await tester.pump();

    expect(tester.getSize(find.text(plot)).height, greaterThan(preview));
  });

  testWidgets('no reveal button without a synopsis', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpisodeCard(
            number: 3,
            title: 'Episode three',
            status: EpisodeStatus.watched,
            onTap: () {},
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('episode-reveal-3')), findsNothing);
  });

  testWidgets('the watched toggle is a 48 px icon button, not a long label', (
    tester,
  ) async {
    await tester.pumpWidget(_card(status: EpisodeStatus.unwatched));

    final toggle = find.byKey(const Key('episode-watched-3'));
    expect(tester.getSize(toggle).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
    expect(find.text('Marcar como visto'), findsNothing);
    expect(find.byTooltip('Marcar como visto'), findsOneWidget);
  });

  testWidgets('only a watched episode shows a tick', (tester) async {
    IconData icon() => tester
        .widget<Icon>(
          find.descendant(
            of: find.byKey(const Key('episode-watched-3')),
            matching: find.byType(Icon),
          ),
        )
        .icon!;

    // A grey tick on an episode not seen yet read as already seen.
    await tester.pumpWidget(_card(status: EpisodeStatus.unwatched));
    expect(
      icon(),
      isNot(anyOf(Icons.check_circle, Icons.check_circle_outline)),
    );

    await tester.pumpWidget(_card(status: EpisodeStatus.watched));
    expect(icon(), Icons.check_circle);
  });

  testWidgets('watching episode shows still, synopsis and progress', (
    tester,
  ) async {
    await tester.pumpWidget(
      _card(status: EpisodeStatus.watching, progress: 0.42),
    );

    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.text('Secret plot twist'), findsOneWidget);
    expect(find.text('Sinopsis oculta para evitar spoilers'), findsNothing);
    expect(find.text('En progreso'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('watched episode shows still and synopsis', (tester) async {
    await tester.pumpWidget(_card(status: EpisodeStatus.watched));

    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.text('Secret plot twist'), findsOneWidget);
    expect(find.text('Sinopsis oculta para evitar spoilers'), findsNothing);
    expect(find.text('Visto'), findsOneWidget);
    expect(find.text('En progreso'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('thumbnail fills the full height of the card', (tester) async {
    await tester.pumpWidget(_card(status: EpisodeStatus.watched));

    final body = tester.getRect(find.byKey(const Key('episode-card-body')));
    final thumbnail = tester.getRect(find.byType(Artwork));
    expect(thumbnail.top, equals(body.top));
    expect(thumbnail.bottom, equals(body.bottom));
  });
}
