import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/session_cleanup.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/main.dart';
import 'package:streamora/shared/widgets/cards.dart';

import '../features/auth/fakes.dart';
import 'download_fakes.dart';

Future<void> _pumpDemoTv(
  WidgetTester tester, {
  bool enterDemo = true,
  String? libraryBlob,
}) async {
  // What a 1080p television reports.
  tester.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        imageCacheClearerProvider.overrideWithValue(() async {}),
        downloadManagerProvider.overrideWithValue(FakeDownloads().manager),
        progressRepositoryProvider.overrideWithValue(
          PrefsProgressRepository(
            reader: Future.value,
            writer: (_) => Future.value(),
          ),
        ),
        libraryRepositoryProvider.overrideWithValue(
          PrefsLibraryRepository(
            reader: () async => libraryBlob,
            writer: (_) => Future.value(),
          ),
        ),
        authRepositoryProvider.overrideWithValue(
          XtreamAuthRepository(
            store: FakeCredentialStore(),
            checker: (_) async {},
          ),
        ),
        catalogRepositoryProvider.overrideWithValue(
          DemoCatalogRepository(
            () => Future.syncValue(
              File('assets/demo/demo.json').readAsStringSync(),
            ),
          ),
        ),
      ],
      child: const StreamoraApp(),
    ),
  );
  await tester.pumpAndSettle();
  if (enterDemo) {
    // The login form is taller than a television.
    await tester.ensureVisible(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('demo')));
    await tester.pumpAndSettle();
  }
}

/// Key of the focused tappable: the focus node sits inside it, so
/// walk up to the nearest keyed ancestor.
Object? _focusedKey() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  Object? key;
  void consider(Key? candidate) {
    if (key == null &&
        candidate is ValueKey<String> &&
        candidate != const Key('focus-ring') &&
        candidate != const Key('hover-glow')) {
      key = candidate;
    }
  }

  consider(context.widget.key);
  context.visitAncestorElements((element) {
    consider(element.widget.key);
    return key == null;
  });
  return key;
}

/// Whether the primary focus sits inside a channel card.
bool _focusInChannelCard(WidgetTester tester) => _focusIn<ChannelCard>(tester);

bool _focusIn<T extends Widget>(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var found = false;
  context.visitAncestorElements((element) {
    if (element.widget is T) found = true;
    return !found;
  });
  return found;
}

String? _focusedText() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  String? text;
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Text && text == null) text = widget.data;
    element.visitChildren(visit);
  }

  context.visitChildElements(visit);
  return text;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Fails unless the focused card is fully inside the window.
void _expectFocusOnScreen(WidgetTester tester, String step) {
  final box =
      FocusManager.instance.primaryFocus!.context!.findRenderObject()!
          as RenderBox;
  final rect = box.localToGlobal(Offset.zero) & box.size;
  final screen = Offset.zero & tester.view.physicalSize / 2;
  expect(
    screen.inflate(1).contains(rect.topLeft) &&
        screen.inflate(1).contains(rect.bottomRight),
    isTrue,
    reason: '$step: focused card at $rect is off the screen $screen',
  );
}

/// Whether focus is on the main tappable of the top-left card [T] on
/// screen: the first result, as a reader would see it.
bool _focusOnFirstCard<T extends Widget>(WidgetTester tester) {
  final focusContext = FocusManager.instance.primaryFocus!.context!;
  final focused = focusContext.findRenderObject()! as RenderBox;
  if (focused.size.width < 120) return false;
  final card = focusContext.findAncestorRenderObjectOfType<RenderBox>();
  Element? cardElement;
  focusContext.visitAncestorElements((element) {
    if (element.widget is T) cardElement = element;
    return cardElement == null;
  });
  if (card == null || cardElement == null) return false;
  final at = (cardElement!.renderObject! as RenderBox).localToGlobal(
    Offset.zero,
  );
  final screen = Offset.zero & tester.view.physicalSize / 2;
  for (final element in find.byType(T).evaluate()) {
    final other = (element.renderObject! as RenderBox).localToGlobal(
      Offset.zero,
    );
    if (!screen.contains(other)) continue;
    if (other.dy < at.dy - 1 ||
        (other.dy - at.dy).abs() <= 1 && other.dx < at.dx - 1) {
      return false;
    }
  }
  return true;
}

void main() {
  testWidgets('shell and Live walk with D-pad, OK and back', (tester) async {
    await _pumpDemoTv(tester);

    // Sensible initial focus: the selected rail section.
    expect(_focusedKey(), const Key('nav-movies'));

    // Rail moves with up/down and OK opens the section.
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedKey(), const Key('nav-live'));
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.text('Buscar canales'), findsOneWidget);
    expect(_focusedKey(), const Key('nav-live'));

    // Right leaves the rail into the Live content, down reaches the
    // channel grid without landing on a hidden section.
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedKey(), isNot(const Key('nav-live')));
    for (var i = 0; i < 4 && !_focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_focusInChannelCard(tester), isTrue);

    // Down walks card to card and the scroll follows the focus.
    for (var i = 0; i < 6; i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focusInChannelCard(tester), isTrue);
    }
    expect(tester.takeException(), isNull);
    // Up reaches the Canales | Guía selector, then the search box;
    // right at the text edge reaches Categorías, and OK opens its
    // panel; back closes the panel instead of leaving Live.
    for (var i = 0; i < 8 && _focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
    }
    expect(_focusInChannelCard(tester), isFalse);
    expect(
      _focusedKey(),
      anyOf(const Key('live-view-channels'), const Key('live-view-guide')),
    );
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedKey(), const Key('category-picker'));
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.text('Elegir qué categorías se ven'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Elegir qué categorías se ven'), findsNothing);
    expect(find.text('Buscar canales'), findsOneWidget);

    // Down from the header returns to the grid.
    await _key(tester, LogicalKeyboardKey.arrowDown);
    for (var i = 0; i < 3 && !_focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_focusInChannelCard(tester), isTrue);
    final rememberedContext = FocusManager.instance.primaryFocus!.context;

    // Back returns to the rail; right again restores the same card.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(_focusedKey(), const Key('nav-live'));
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(FocusManager.instance.primaryFocus!.context, rememberedContext);

    // Up to the selector, right to Guía and OK opens the programme
    // guide; down walks into its blocks without leaving Live.
    for (var i = 0; i < 8 && _focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
    }
    if (_focusedKey() == const Key('category-picker')) {
      // From Categorías: left to the search box, down to Canales.
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    if (_focusedKey() == const Key('live-view-channels')) {
      await _key(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(_focusedKey(), const Key('live-view-guide'));
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.byKey(const Key('epg-guide-grid')), findsOneWidget);
    for (var i = 0; i < 4 && !'${_focusedKey()}'.contains('epg-block'); i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    expect('${_focusedKey()}', contains('epg-'));
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect('${_focusedKey()}', contains('epg-'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Movies walk with D-pad and detail restores the poster', (
    tester,
  ) async {
    await _pumpDemoTv(tester);
    expect(_focusedKey(), const Key('nav-movies'));

    // Right enters Movies on the first poster, not the search box.
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusIn<PosterCard>(tester), isTrue);
    final firstPoster = FocusManager.instance.primaryFocus!.context;

    // Right and down walk poster to poster; up returns toward the header.
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusIn<PosterCard>(tester), isTrue);
    expect(FocusManager.instance.primaryFocus!.context, isNot(firstPoster));
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusIn<PosterCard>(tester), isTrue);
    for (var i = 0; i < 8 && _focusIn<PosterCard>(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
    }
    expect(_focusIn<PosterCard>(tester), isFalse);

    // Header: right at the text edge reaches Categorías, down returns
    // to a poster.
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedKey(), const Key('category-picker'));
    await _key(tester, LogicalKeyboardKey.arrowDown);
    for (var i = 0; i < 3 && !_focusIn<PosterCard>(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_focusIn<PosterCard>(tester), isTrue);
    final rememberedPoster = FocusManager.instance.primaryFocus!.context;

    // OK opens the detail with focus on Reproducir; right reaches
    // Mi lista.
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.text('Reproducir'), findsOneWidget);
    expect(_focusedText(), 'Reproducir');
    // In sight without scrolling: a television is 540 px high.
    expect(tester.getRect(find.text('Reproducir')).bottom, lessThan(530));
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(), 'Mi lista');

    // Back returns to the same poster.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus!.context, rememberedPoster);
  });

  testWidgets('the channel grid scrolls to follow the focus', (tester) async {
    await _pumpDemoTv(tester);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    for (var i = 0; i < 4 && !_focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_focusInChannelCard(tester), isTrue);

    for (var i = 1; i <= 8; i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focusInChannelCard(tester), isTrue);
      _expectFocusOnScreen(tester, 'down $i');
    }
    for (var i = 1; i <= 8 && _focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
      if (_focusInChannelCard(tester)) _expectFocusOnScreen(tester, 'up $i');
    }
  });

  testWidgets('poster rows scroll to follow the focus', (tester) async {
    await _pumpDemoTv(tester);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusIn<PosterCard>(tester), isTrue);

    for (var i = 1; i <= 10; i++) {
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_focusIn<PosterCard>(tester), isTrue);
      _expectFocusOnScreen(tester, 'right $i');
    }
    for (var i = 1; i <= 10; i++) {
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      _expectFocusOnScreen(tester, 'left $i');
    }
    for (var i = 1; i <= 6; i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focusIn<PosterCard>(tester), isTrue);
      _expectFocusOnScreen(tester, 'down $i');
    }
  });

  testWidgets('back from the content returns to the section on display', (
    tester,
  ) async {
    await _pumpDemoTv(tester);
    expect(_focusedKey(), const Key('nav-movies'));

    // Walk the rail down to Mi lista without opening it: Movies is
    // still on display when focus enters the content.
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedKey(), const Key('nav-library'));
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusIn<PosterCard>(tester), isTrue);

    await _key(tester, LogicalKeyboardKey.escape);
    expect(_focusedKey(), const Key('nav-movies'));
  });

  testWidgets('down from the search box goes to the first result', (
    tester,
  ) async {
    await _pumpDemoTv(tester);
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.enterText(find.byType(TextField).first, 'e');
    await tester.pumpAndSettle();
    expect(find.byType(PosterCard), findsWidgets);

    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusOnFirstCard<PosterCard>(tester), isTrue);
  });

  testWidgets('down from the Live search reaches Canales, then a card', (
    tester,
  ) async {
    await _pumpDemoTv(tester);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.showKeyboard(find.byType(TextField).first);
    await tester.pumpAndSettle();

    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedKey(), const Key('live-view-channels'));
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusOnFirstCard<ChannelCard>(tester), isTrue);
  });

  testWidgets('the menu key and a right click open the poster menu', (
    tester,
  ) async {
    await _pumpDemoTv(tester);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusIn<PosterCard>(tester), isTrue);

    await _key(tester, LogicalKeyboardKey.contextMenu);
    expect(find.byKey(const Key('poster-menu-add-movies')), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('poster-menu-add-movies')), findsNothing);

    await tester.tap(
      find.byType(PosterCard).hitTestable().first,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('poster-menu-add-movies')), findsOneWidget);
  });

  testWidgets('the Canales | Guía selector shows the focus ring', (
    tester,
  ) async {
    await _pumpDemoTv(tester);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    for (var i = 0; i < 4 && !_focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    for (var i = 0; i < 8 && _focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
    }
    expect(
      _focusedKey(),
      anyOf(const Key('live-view-channels'), const Key('live-view-guide')),
    );

    final ring = find.ancestor(
      of: find.byKey(_focusedKey()! as Key),
      matching: find.byKey(const Key('focus-ring')),
    );
    expect(ring, findsOneWidget);
    final box = tester.widget<DecoratedBox>(ring);
    expect((box.decoration as BoxDecoration).border, isNotNull);
  });

  testWidgets('Series walk with D-pad and detail reaches episodes', (
    tester,
  ) async {
    await _pumpDemoTv(tester);

    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedKey(), const Key('nav-series'));
    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusIn<PosterCard>(tester), isTrue);
    final rememberedPoster = FocusManager.instance.primaryFocus!.context;

    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.byKey(const Key('series-play')), findsOneWidget);
    expect(_focusIn<FilledButton>(tester), isTrue);
    expect(
      tester.getRect(find.byKey(const Key('series-play'))).bottom,
      lessThan(540),
    );

    // Down walks through the actions toward seasons and episodes.
    var reachedEpisode = false;
    for (var i = 0; i < 10 && !reachedEpisode; i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
      reachedEpisode = _focusIn<EpisodeCard>(tester);
    }
    expect(reachedEpisode, isTrue);
    expect(tester.takeException(), isNull);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus!.context, rememberedPoster);
  });

  testWidgets('down from the seasons lands on the first episode', (
    tester,
  ) async {
    await _pumpDemoTv(tester);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    await _key(tester, LogicalKeyboardKey.enter);
    for (var i = 0; i < 10 && !_focusIn<ChoiceChip>(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_focusIn<ChoiceChip>(tester), isTrue, reason: 'a season chip');

    await _key(tester, LogicalKeyboardKey.arrowDown);

    // The card, not the download button over its picture.
    expect(_focusedKey(), const Key('episode-card-body'));
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EpisodeCard>()
          ?.number,
      1,
    );
  });

  testWidgets('one press of down or up moves from episode to episode', (
    tester,
  ) async {
    await _pumpDemoTv(tester);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    await _key(tester, LogicalKeyboardKey.enter);
    for (var i = 0; i < 10 && !_focusIn<EpisodeCard>(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    int? episode() => FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EpisodeCard>()
        ?.number;
    final first = episode()!;

    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(episode(), first + 1);
    expect(_focusedKey(), const Key('episode-card-body'));
    _expectFocusOnScreen(tester, 'next episode');
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(episode(), first + 2);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(episode(), first + 1);
    expect(_focusedKey(), const Key('episode-card-body'));

    // The download button is still one press to the right.
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedKey(), const Key('download-button'));
    expect(episode(), first + 1);
    await _key(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focusedKey(), const Key('episode-card-body'));
    await _key(tester, LogicalKeyboardKey.arrowRight);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(episode(), first + 2);
  });

  testWidgets('login walks with D-pad and text fields let focus leave', (
    tester,
  ) async {
    await _pumpDemoTv(tester, enterDemo: false);

    // Initial focus on the selected source; right picks M3U with OK.
    expect(_focusedKey(), const Key('source-xtream'));
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedKey(), const Key('source-m3u'));
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.byKey(const Key('playlist-url')), findsOneWidget);

    // Down enters the playlist field; a long pasted URL stays put and
    // down still leaves the field instead of trapping the remote.
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedKey(), const Key('playlist-url'));
    await tester.enterText(
      find.byKey(const Key('playlist-url')),
      'https://example.com/${'a' * 120}.m3u',
    );
    await tester.pumpAndSettle();
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedKey(), const Key('epg-url'));
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedKey(), const Key('login'));
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedKey(), const Key('demo'));
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(_focusedKey(), const Key('login'));
  });

  testWidgets('My List folders and titles walk with D-pad and menu key', (
    tester,
  ) async {
    await _pumpDemoTv(
      tester,
      libraryBlob:
          '{"folders":[],"items":['
          '{"key":"movie:2","kind":"movie","id":2,'
          '"folderId":"movies","addedAtMs":2},'
          '{"key":"movie:1","kind":"movie","id":1,'
          '"folderId":"movies","addedAtMs":1}]}',
    );

    // Rail down to Mi lista, OK opens it, right enters the first folder.
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_focusedKey(), const Key('nav-library'));
    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedKey(), const Key('library-folder-movies'));

    // Right walks folder to folder; the menu key opens folder options.
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedKey(), const Key('library-folder-series'));
    await _key(tester, LogicalKeyboardKey.arrowLeft);
    expect(_focusedKey(), const Key('library-folder-movies'));
    await _key(tester, LogicalKeyboardKey.contextMenu);
    expect(find.byKey(const Key('library-folder-sort')), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(_focusedKey(), const Key('library-folder-movies'));

    // OK opens the folder on its first title; menu key opens its options.
    await _key(tester, LogicalKeyboardKey.enter);
    expect(_focusIn<PosterCard>(tester), isTrue);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusIn<PosterCard>(tester), isTrue);
    await _key(tester, LogicalKeyboardKey.contextMenu);
    expect(find.byKey(const Key('library-item-remove')), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();

    // Back closes the folder and restores its tile; back again to rail.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(_focusedKey(), const Key('library-folder-movies'));
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(_focusedKey(), const Key('nav-library'));
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedKey(), const Key('library-folder-movies'));
  });
}
