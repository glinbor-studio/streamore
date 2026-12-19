import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/continue_watching.dart';
import 'package:streamora/app/library_screen.dart';
import 'package:streamora/app/session_cleanup.dart';
import 'package:streamora/features/catalog/presentation/live_screen.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/features/catalog/presentation/series_screen.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/layout.dart';
import 'package:streamora/shared/widgets/logo.dart';
import 'package:streamora/shared/widgets/nav.dart';

/// Adaptive home: floating pill bar on phones, slim icon rail on wide
/// windows.
class AdaptiveShell extends ConsumerStatefulWidget {
  /// Creates the shell.
  const new({super.key});

  @override
  ConsumerState<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends ConsumerState<AdaptiveShell> {
  int _index = 1;
  final Set<int> _visited = {1};

  static const List<NavItem> _items = [
    NavItem(
      id: 'live',
      label: 'TV en directo',
      icon: Icons.live_tv_outlined,
      selectedIcon: Icons.live_tv,
    ),
    NavItem(
      id: 'movies',
      label: 'Películas',
      icon: Icons.movie_outlined,
      selectedIcon: Icons.movie,
    ),
    NavItem(
      id: 'series',
      label: 'Series',
      icon: Icons.tv_outlined,
      selectedIcon: Icons.tv,
    ),
    NavItem(
      id: 'library',
      label: 'Mi lista',
      icon: Icons.bookmark_border,
      selectedIcon: Icons.bookmark,
    ),
  ];

  List<Widget> get _screens => [
    const LiveScreen(),
    const MoviesScreen(
      continueWatching: ContinueWatchingSection(kind: PlaybackKind.movie),
    ),
    const SeriesScreen(),
    LibraryScreen(
      onExplore: (kind) => _select(kind == LibraryKind.series ? 2 : 1),
    ),
  ];

  void _select(int i) => setState(() {
    _index = i;
    _visited.add(i);
  });

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final screens = _screens;
    final body = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < screens.length; i++)
          if (_visited.contains(i)) screens[i] else const SizedBox.shrink(),
      ],
    );

    if (isWide) {
      return _Glow(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Row(
            children: [
              IconRail(
                items: _items,
                extended:
                    MediaQuery.sizeOf(context).width >= railExtendedBreakpoint,
                selectedIndex: _index,
                onSelected: _select,
                onLogout: () => unawaited(_confirmSignOut(context)),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }

    return _Glow(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        appBar: AppBar(
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StreamoraLogo(size: 30),
              SizedBox(width: 8),
              Text(
                'Streamore',
                style: TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          actions: [
            PopupMenuButton<void>(
              key: const Key('profile-menu'),
              tooltip: 'Cuenta',
              icon: const Icon(
                Icons.account_circle_outlined,
                color: AppColors.textMuted,
              ),
              itemBuilder: (context) => [
                PopupMenuItem<void>(
                  key: const Key('logout'),
                  onTap: () => unawaited(_confirmSignOut(context)),
                  child: const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.logout),
                    title: Text('Cerrar sesión'),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: body,
        bottomNavigationBar: FloatingPillNavBar(
          items: _items,
          selectedIndex: _index,
          onSelected: _select,
        ),
      ),
    );
  }
}

/// The navy background with a soft blue light at its top, behind the bars
/// and the screens alike so no seam shows between them.
class _Glow extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const Key('shell-glow'),
    decoration: const BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(0, -1.3),
        radius: 1.1,
        colors: [Color(0xFF1C3D68), Color(0xFF0E1E33), AppColors.background],
        stops: [0, 0.45, 0.8],
      ),
    ),
    child: child,
  );
}

/// Asks before signing out: it wipes the list, the progress and the downloads.
Future<void> _confirmSignOut(BuildContext context) async {
  final container = ProviderScope.containerOf(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('¿Cerrar sesión?'),
      content: const Text(
        'Se borrarán tu lista, tu progreso, las marcas de visto y las '
        'descargas de este dispositivo.',
      ),
      actions: [
        TextButton(
          key: const Key('logout-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          key: const Key('logout-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text(
            'Cerrar sesión',
            style: TextStyle(color: AppColors.live),
          ),
        ),
      ],
    ),
  );
  if (confirmed ?? false) await signOut(container);
}
