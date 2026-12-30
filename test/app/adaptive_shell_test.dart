import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/downloads.dart';
import 'package:streamora/app/library.dart';
import 'package:streamora/app/session_cleanup.dart';
import 'package:streamora/app/shell.dart';
import 'package:streamora/features/auth/data/xtream_auth_repository.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/data/demo_catalog_repository.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/library/data/prefs_library_repository.dart';
import 'package:streamora/features/player/data/prefs_progress_repository.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/main.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/nav.dart';

import '../features/auth/fakes.dart';
import 'download_fakes.dart';

Future<void> pumpDemo(
  WidgetTester tester,
  Size size, {
  bool television = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        televisionProvider.overrideWith((ref) => television),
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
  final demo = find.byKey(const Key('demo'));
  await tester.ensureVisible(demo);
  await tester.pumpAndSettle();
  await tester.tap(demo);
  await tester.pumpAndSettle();
}

void main() {
  for (final size in const [Size(360, 800), Size(1280, 800)]) {
    testWidgets('movies lay out without errors at ${size.width.toInt()} px', (
      tester,
    ) async {
      await pumpDemo(tester, size);
      expect(find.byType(AdaptiveShell), findsOneWidget);
      expect(find.text('Buscar películas'), findsOneWidget);
      expect(find.text('Más información'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('phone width uses a bottom NavigationBar', (tester) async {
    await pumpDemo(tester, const Size(360, 800));
    expect(find.byType(FloatingPillNavBar), findsOneWidget);
    expect(find.byType(IconRail), findsNothing);
  });

  testWidgets('desktop width does not reserve an empty app bar', (
    tester,
  ) async {
    await pumpDemo(tester, const Size(1280, 800));
    expect(find.byType(AppBar), findsNothing);
    // The rail and the content start at the very top of the window.
    expect(tester.getTopLeft(find.byType(IconRail)).dy, 0);
    expect(tester.getTopLeft(find.byType(AdaptiveShell)).dy, 0);
  });

  for (final size in const [Size(360, 800), Size(1280, 800)]) {
    testWidgets('the background is plain navy (${size.width.toInt()} px)', (
      tester,
    ) async {
      await pumpDemo(tester, size);
      expect(find.byKey(const Key('shell-glow')), findsNothing);
      final scaffold = tester.widget<Scaffold>(
        find
            .descendant(
              of: find.byType(AdaptiveShell),
              matching: find.byType(Scaffold),
            )
            .first,
      );
      expect(
        scaffold.backgroundColor ?? AppTheme.dark().scaffoldBackgroundColor,
        AppColors.background,
      );
    });
  }

  testWidgets('phone width keeps its app bar with the logo', (tester) async {
    await pumpDemo(tester, const Size(360, 800));
    expect(find.byType(AppBar), findsOneWidget);
  });

  testWidgets('on a phone sign-out hides in the account menu', (tester) async {
    await pumpDemo(tester, const Size(360, 800));
    expect(find.byKey(const Key('logout')), findsNothing);

    await tester.tap(find.byKey(const Key('profile-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('logout')), findsOneWidget);
  });

  testWidgets('desktop width uses a NavigationRail', (tester) async {
    await pumpDemo(tester, const Size(700, 900));
    expect(find.byType(IconRail), findsOneWidget);
    expect(find.byType(FloatingPillNavBar), findsNothing);
  });

  testWidgets('labels sit beside the icons from the extended breakpoint', (
    tester,
  ) async {
    await pumpDemo(tester, const Size(1280, 800));
    expect(tester.widget<IconRail>(find.byType(IconRail)).extended, isTrue);
    expect(find.text('TV en directo'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
  });

  testWidgets('labels sit under the icons on a narrow desktop window', (
    tester,
  ) async {
    await pumpDemo(tester, const Size(700, 900));
    expect(tester.widget<IconRail>(find.byType(IconRail)).extended, isFalse);
    expect(find.text('TV en directo'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
  });

  testWidgets('series and live sections render', (tester) async {
    await pumpDemo(tester, const Size(1280, 800));
    await tester.tap(find.byKey(const Key('nav-series')));
    await tester.pumpAndSettle();
    expect(find.text('Buscar series'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-live')));
    await tester.pumpAndSettle();
    expect(find.text('Buscar canales'), findsOneWidget);
    expect(find.byType(ChannelCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(1280, 800), Size(360, 800)]) {
    testWidgets('downloads live in Mi lista, not in the menu at '
        '${size.width.toInt()} px', (tester) async {
      await pumpDemo(tester, size);

      expect(find.byKey(const Key('nav-downloads')), findsNothing);
      await tester.tap(find.byKey(const Key('nav-library')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('library-folder-downloads')), findsOneWidget);
    });
  }

  testWidgets('library tab lists the built-in folders', (tester) async {
    await pumpDemo(tester, const Size(1280, 800));
    await tester.tap(find.byKey(const Key('nav-library')));
    await tester.pumpAndSettle();

    expect(find.text('Mi lista'), findsWidgets);
    expect(find.byKey(const Key('library-folder-movies')), findsOneWidget);
    expect(find.byKey(const Key('library-folder-series')), findsOneWidget);
    expect(find.byKey(const Key('library-new-folder')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('library header sits at the top and its button works', (
    tester,
  ) async {
    await pumpDemo(tester, const Size(1280, 800));
    await tester.tap(find.byKey(const Key('nav-library')));
    await tester.pumpAndSettle();

    final top = tester
        .getTopLeft(find.byKey(const Key('library-new-folder')))
        .dy;
    expect(top, greaterThanOrEqualTo(0));

    await tester.tap(find.byKey(const Key('library-new-folder')));
    await tester.pumpAndSettle();
    expect(find.text('Nueva carpeta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
