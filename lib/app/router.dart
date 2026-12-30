import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/programme_reminder_host.dart';
import 'package:streamora/app/shell.dart';
import 'package:streamora/app/sync_screen.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/auth/presentation/login_screen.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/player_screen.dart';
import 'package:streamora/shared/perf/perf_metrics.dart';

/// Application router with an authentication guard.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  var homeMarked = false;
  ref
    ..listen(authControllerProvider, (_, _) => refresh.value++)
    ..onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;
      if (auth.isLoading) return location == '/splash' ? null : '/splash';
      final loggedIn = auth.value != null;
      if (!loggedIn) return location == '/login' ? null : '/login';
      if (location == '/') {
        if (!homeMarked) {
          homeMarked = true;
          perfMark('streamora.home.ready');
        }
        return null;
      }
      return (location == '/login' || location == '/splash') ? '/' : null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/',
        builder: (_, _) => const ProgrammeReminderHost(
          child: SyncLinkHost(child: AdaptiveShell()),
        ),
      ),
      GoRoute(
        path: '/player',
        builder: (_, state) =>
            PlayerScreen(target: state.extra! as PlaybackTarget),
      ),
    ],
  );
});
