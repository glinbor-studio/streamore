import 'dart:io';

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

Future<void> _pumpDemoTv(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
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
            reader: Future.value,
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
  await tester.tap(find.byKey(const Key('demo')));
  await tester.pumpAndSettle();
}

/// Key of the focused tappable: the focus node sits inside it, so
/// walk up to the nearest keyed ancestor.
Object? _focusedKey() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  Object? key = context.widget.key;
  context.visitAncestorElements((element) {
    key ??= element.widget.key;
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
    // Up reaches the search box, right at the text edge reaches
    // Categorías, and OK opens its panel; back closes the panel
    // instead of leaving Live.
    for (var i = 0; i < 8 && _focusInChannelCard(tester); i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
    }
    expect(_focusInChannelCard(tester), isFalse);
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
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_focusedText(), 'Mi lista');

    // Back returns to the same poster.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus!.context, rememberedPoster);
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
}
