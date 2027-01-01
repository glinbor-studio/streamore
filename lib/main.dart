import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:streamora/app/composition.dart';
import 'package:streamora/app/escape_back.dart';
import 'package:streamora/app/router.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/shared/perf/perf_metrics.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/focus_visibility.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  perfMark('streamora.process.start');
  MediaKit.ensureInitialized();
  perfMark('streamora.mediacit.ready');
  runApp(ProviderScope(overrides: appOverrides, child: const StreamoraApp()));
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => perfMark('streamora.first.frame'),
  );
}

/// Lets mouse, touch and touchpad drag scrollables (needed on Windows).
class AppScrollBehavior extends MaterialScrollBehavior {
  /// Creates the behavior.
  const new();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.mouse,
    PointerDeviceKind.touch,
    // Two fingers on a laptop touchpad.
    PointerDeviceKind.trackpad,
  };
}

/// Root widget of the Streamore application.
class StreamoraApp extends ConsumerWidget {
  /// Creates the root widget.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // The focus ring only shows for arrows, Tab or the television
    // remote; on a television it shows from the start.
    return FocusVisibility(
      televisionLoader: () => ref.read(televisionProvider.future),
      builder: (context, ringVisible) => MaterialApp.router(
        title: 'Streamore',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const AppScrollBehavior(),
        routerConfig: router,
        builder: (context, child) => EscapeGoesBack(
          navigatorKey: router.routerDelegate.navigatorKey,
          inPlayer: () => router.state.matchedLocation == '/player',
          child: child ?? const SizedBox.shrink(),
        ),
        theme: AppTheme.dark(focusRingVisible: ringVisible),
      ),
    );
  }
}
