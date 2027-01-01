import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/app/app_shortcuts.dart';
import 'package:streamora/app/backup_screen.dart';
import 'package:streamora/app/continue_watching.dart';
import 'package:streamora/app/edit_account.dart';
import 'package:streamora/app/help.dart';
import 'package:streamora/app/library_screen.dart';
import 'package:streamora/app/library_widgets.dart';
import 'package:streamora/app/session_cleanup.dart';
import 'package:streamora/features/auth/domain/auth_session.dart';
import 'package:streamora/features/auth/presentation/auth_providers.dart';
import 'package:streamora/features/catalog/presentation/catalog_widgets.dart';
import 'package:streamora/features/catalog/presentation/live_screen.dart';
import 'package:streamora/features/catalog/presentation/movies_screen.dart';
import 'package:streamora/features/catalog/presentation/series_screen.dart';
import 'package:streamora/features/library/domain/library_item.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/updates/presentation/update_dialog.dart';
import 'package:streamora/features/updates/presentation/update_providers.dart';
import 'package:streamora/features/updates/presentation/updates_screen.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/cards.dart';
import 'package:streamora/shared/widgets/directional_text_field.dart';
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

  /// Focus zones of the wide layout: the rail and the content beside
  /// it. Each scope remembers its last focused child, so a remote
  /// returns to the card or section it left instead of starting over.
  final FocusScopeNode _railScope = FocusScopeNode(debugLabel: 'rail');
  final FocusScopeNode _bodyScope = FocusScopeNode(debugLabel: 'body');
  bool _focusInBody = false;

  @override
  void initState() {
    super.initState();
    // The shell only exists once signed in, so the update notice
    // never covers sign-in. It is checked once per app opening:
    // Later prompts again next opening, No silences the version.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_maybeShowUpdateNotice());
    });
  }

  Future<void> _maybeShowUpdateNotice() async {
    final shouldPrompt = await ref
        .read(updateControllerProvider.notifier)
        .checkOnLaunch();
    if (!mounted || !shouldPrompt) return;
    // Never interrupt playback: if the player already opened,
    // the pending dot and the updates screen still carry it.
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    await showUpdateNoticeDialog(context);
  }

  /// Opens the account form, or null when there is no account: the demo.
  VoidCallback? _editAccount() {
    final session = ref.watch(authControllerProvider).value;
    return session == null || session is DemoSession
        ? null
        : () => unawaited(openEditAccount(context, session));
  }

  VoidCallback? _openBackup() {
    final session = ref.watch(authControllerProvider).value;
    if (session == null || session is DemoSession) return null;
    return () => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const BackupScreen()));
  }

  void _openUpdates() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const UpdatesScreen()));
  }

  @override
  void dispose() {
    _railScope.dispose();
    _bodyScope.dispose();
    super.dispose();
  }

  /// Right from the rail enters the content where it was left, or on
  /// its first card: landing in the search box would open the
  /// on-screen keyboard before the user asked to type.
  KeyEventResult _railKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    final remembered = _bodyScope.focusedChild;
    final rememberedContext = remembered?.context;
    if (remembered != null && rememberedContext != null) {
      // The memory may point into a section that is no longer on
      // display after switching with the rail; only restore focus
      // that is still visible.
      var hidden = false;
      rememberedContext.visitAncestorElements((element) {
        final widget = element.widget;
        if (widget is ExcludeFocus && widget.excluding) hidden = true;
        return !hidden;
      });
      if (!hidden) {
        remembered.requestFocus();
        return KeyEventResult.handled;
      }
    }
    // First card on screen, topmost then leftmost: the
    // traversal order alone lands in the grid below the rows.
    FocusNode? first;
    Offset? firstAt;
    for (final candidate in _bodyScope.traversalDescendants) {
      final context = candidate.context;
      if (context == null || !candidate.canRequestFocus) continue;
      var inCard = false;
      context.visitAncestorElements((element) {
        if (element.widget is ChannelCard ||
            element.widget is PosterCard ||
            element.widget is FolderTile ||
            element.widget is FolderRow) {
          inCard = true;
        }
        return !inCard;
      });
      final box = context.findRenderObject();
      if (!inCard || box is! RenderBox || !box.hasSize) continue;
      // The card body is the large tappable; the star and the
      // quality chip inside it are small.
      if (box.size.width < 120) continue;
      final at = box.localToGlobal(Offset.zero);
      if (firstAt == null ||
          at.dy < firstAt.dy - 1 ||
          (at.dy - firstAt.dy).abs() <= 1 && at.dx < firstAt.dx) {
        first = candidate;
        firstAt = at;
      }
    }
    if (first != null) {
      first.requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Arrows move card to card in Live and in the poster
  /// sections: the default directional
  /// traversal stops on the star and quality chip inside each card,
  /// which makes a remote walk feel broken. Tab still reaches those
  /// buttons, and quality also opens on long press.
  KeyEventResult _bodyKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => TraversalDirection.left,
      LogicalKeyboardKey.arrowRight => TraversalDirection.right,
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      _ => null,
    };
    final current = FocusManager.instance.primaryFocus;
    final currentContext = current?.context;
    if (direction == null || current == null || currentContext == null) {
      return KeyEventResult.ignored;
    }
    bool isCardBody(BuildContext context) {
      var inCard = false;
      context.visitAncestorElements((element) {
        if (element.widget is ChannelCard ||
            element.widget is PosterCard ||
            element.widget is FolderTile ||
            element.widget is FolderRow) {
          inCard = true;
        }
        return !inCard;
      });
      final box = context.findRenderObject();
      return inCard && box is RenderBox && box.hasSize && box.size.width >= 120;
    }

    if (!isCardBody(currentContext)) {
      // Down from a header control (the Canales | Guía selector) into
      // the cards: the first card of the row, not the star of
      // whichever card is nearest.
      if (direction != TraversalDirection.down) return KeyEventResult.ignored;
      final card = rowBelow(current).where((n) {
        final context = n.context;
        return context != null && isCardBody(context);
      }).firstOrNull;
      if (card == null) return KeyEventResult.ignored;
      card.requestFocus();
      Scrollable.ensureVisible(
        card.context!,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      return KeyEventResult.handled;
    }
    final currentBox = currentContext.findRenderObject()! as RenderBox;
    final from = currentBox.localToGlobal(currentBox.size.center(Offset.zero));
    FocusNode? best;
    var bestScore = double.infinity;
    for (final candidate in _bodyScope.traversalDescendants) {
      final context = candidate.context;
      if (context == null ||
          candidate == current ||
          !candidate.canRequestFocus ||
          !isCardBody(context)) {
        continue;
      }
      final box = context.findRenderObject()! as RenderBox;
      final to = box.localToGlobal(box.size.center(Offset.zero));
      final dx = to.dx - from.dx;
      final dy = to.dy - from.dy;
      final primary = switch (direction) {
        TraversalDirection.left => -dx,
        TraversalDirection.right => dx,
        TraversalDirection.up => -dy,
        TraversalDirection.down => dy,
      };
      if (primary <= 1) continue;
      final secondary =
          direction == TraversalDirection.left ||
              direction == TraversalDirection.right
          ? dy.abs()
          : dx.abs();
      // Same row/column first, then nearest.
      final score = secondary * 4 + primary;
      if (score < bestScore) {
        bestScore = score;
        best = candidate;
      }
    }
    if (best == null) return KeyEventResult.ignored;
    best.requestFocus();
    // Plain requestFocus does not scroll, unlike the default
    // traversal: bring the card into view in rows and grids.
    Scrollable.ensureVisible(
      best.context!,
      alignmentPolicy:
          direction == TraversalDirection.left ||
              direction == TraversalDirection.up
          ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
          : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    return KeyEventResult.handled;
  }

  /// Back from the content lands on the section on display, not on
  /// whatever rail entry was focused last: walking the rail without
  /// OK, or Ctrl+1..4, leaves that memory on another section.
  void _focusCurrentNav() {
    final key = Key('nav-${_items[_index].id}');
    for (final node in _railScope.traversalDescendants) {
      final context = node.context;
      if (context == null) continue;
      var match = context.widget.key == key;
      if (!match) {
        context.visitAncestorElements((element) {
          match = element.widget.key == key;
          return !match && element.widget is! IconRail;
        });
      }
      if (match) {
        node.requestFocus();
        return;
      }
    }
    _railScope.requestFocus();
  }

  void _bodyFocusChanged(bool focused) {
    if (_focusInBody != focused) setState(() => _focusInBody = focused);
  }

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
      icon: AppIcons.series,
      selectedIcon: AppIcons.seriesSelected,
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

  /// Focuses the search box of the section on display, when it has one.
  bool _focusSearch() {
    for (final node in _bodyScope.traversalDescendants) {
      final search = node.context?.findAncestorWidgetOfExactType<SearchField>();
      if (search == null) continue;
      node.requestFocus();
      return true;
    }
    return false;
  }

  /// Ctrl and a number: with the focus on the menu, it moves to the
  /// section opened, so the menu never shows one and focus another.
  void _selectFromKeyboard(int i) {
    final onMenu = _railScope.hasFocus;
    _select(i);
    if (onMenu) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusCurrentNav());
    }
  }

  @override
  Widget build(BuildContext context) => AppShortcuts(
    onSection: _selectFromKeyboard,
    onSearch: _focusSearch,
    child: _shell(context),
  );

  Widget _shell(BuildContext context) {
    final updatesPending = ref.watch(
      updateControllerProvider.select((state) => state.pending),
    );
    final isWide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final screens = _screens;
    final body = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < screens.length; i++)
          if (_visited.contains(i))
            // Hidden sections keep their state but stay out of the
            // remote's path: without this the D-pad wanders into
            // screens that are not on display.
            ExcludeFocus(excluding: i != _index, child: screens[i])
          else
            const SizedBox.shrink(),
      ],
    );

    final editAccount = _editAccount();
    final openBackup = _openBackup();
    final television = ref.watch(televisionProvider).value ?? false;
    void openHelp() => unawaited(showHelp(context, television: television));
    if (isWide) {
      // Back is predictable with a remote: panels and dialogs above
      // this route close first, then back returns from the content
      // to the rail, and only on the rail does it leave the app.
      return PopScope(
        canPop: !_focusInBody,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _focusCurrentNav();
        },
        child: Scaffold(
          body: Row(
            children: [
              FocusScope(
                node: _railScope,
                child: Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: _railKey,
                  child: IconRail(
                    items: _items,
                    extended:
                        MediaQuery.sizeOf(context).width >=
                        railExtendedBreakpoint,
                    selectedIndex: _index,
                    onSelected: _select,
                    onLogout: () => unawaited(_confirmSignOut(context)),
                    onHelp: openHelp,
                    onUpdates: _openUpdates,
                    onEditAccount: editAccount,
                    onBackup: openBackup,
                    updatesPending: updatesPending,
                  ),
                ),
              ),
              Expanded(
                child: FocusScope(
                  node: _bodyScope,
                  onFocusChange: _bodyFocusChanged,
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: _bodyKey,
                    child: body,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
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
                key: const Key('help'),
                onTap: openHelp,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.help_outline),
                  title: Text('Ayuda'),
                ),
              ),
              PopupMenuItem<void>(
                key: const Key('updates'),
                onTap: _openUpdates,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.system_update_alt),
                      if (updatesPending)
                        Positioned(
                          key: const Key('updates-pending-dot'),
                          top: -2,
                          right: -4,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: AppColors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  title: const Text('Actualizaciones'),
                ),
              ),
              if (editAccount != null)
                PopupMenuItem<void>(
                  key: const Key('edit-account'),
                  onTap: editAccount,
                  child: const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.manage_accounts_outlined),
                    title: Text('Editar cuenta'),
                  ),
                ),
              if (openBackup != null)
                PopupMenuItem<void>(
                  key: const Key('backup'),
                  onTap: openBackup,
                  child: const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.sync),
                    title: Text('Sincronizar y copia'),
                  ),
                ),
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
    );
  }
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
          clipBehavior: Clip.none,
          key: const Key('logout-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          clipBehavior: Clip.none,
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
