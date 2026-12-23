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
bool _focusInChannelCard(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  var found = false;
  context.visitAncestorElements((element) {
    if (element.widget is ChannelCard) found = true;
    return !found;
  });
  return found;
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
}
