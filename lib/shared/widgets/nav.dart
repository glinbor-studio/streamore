import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';
import 'package:streamora/shared/widgets/logo.dart';

/// Set to false to skip the blur behind the floating bar (low-end devices).
const enableNavBlur = true;

/// One entry of the main navigation.
class NavItem {
  /// Creates an entry. [id] is used to build stable widget keys.
  const new({
    required this.id,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  /// Short identifier, e.g. `movies`.
  final String id;

  /// Human readable label (also used as tooltip).
  final String label;

  /// Icon when not selected.
  final IconData icon;

  /// Icon when selected.
  final IconData selectedIcon;
}

/// Floating glass navigation bar for phones: every destination shows its
/// icon and name in an equal slot, and a glowing pill slides under the
/// selected one.
class FloatingPillNavBar extends StatelessWidget {
  /// Creates the bar.
  const new({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  /// Entries to show.
  final List<NavItem> items;

  /// Currently selected index.
  final int selectedIndex;

  /// Called with the tapped index.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final slide = still ? Duration.zero : const Duration(milliseconds: 380);
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: enableNavBlur ? 0.62 : 0.94),
        borderRadius: BorderRadius.circular(AppRadii.large),
        border: Border.all(color: AppColors.text.withValues(alpha: 0.10)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          height: 54,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / items.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: slide,
                    curve: Curves.easeOutBack,
                    left: slot * selectedIndex,
                    top: 0,
                    bottom: 0,
                    width: slot,
                    child: DecoratedBox(
                      key: const Key('nav-pill'),
                      decoration: BoxDecoration(
                        color: AppColors.fill,
                        borderRadius: BorderRadius.circular(AppRadii.medium),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _PillItem(
                            item: items[i],
                            selected: i == selectedIndex,
                            still: still,
                            onTap: () => onSelected(i),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.large),
            boxShadow: const [
              BoxShadow(
                color: Color(0x80000000),
                blurRadius: 34,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.large),
            child: enableNavBlur
                ? BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                    child: bar,
                  )
                : bar,
          ),
        ),
      ),
    );
  }
}

class _PillItem extends StatelessWidget {
  const new({
    required this.item,
    required this.selected,
    required this.still,
    required this.onTap,
  });

  final NavItem item;
  final bool selected;
  final bool still;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: item.label,
      child: FocusRing(
        borderRadius: AppRadii.medium,
        child: InkWell(
          key: Key('nav-${item.id}'),
          borderRadius: BorderRadius.circular(AppRadii.medium),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.12 : 1,
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                child: Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 22,
                  color: selected ? AppColors.onFill : AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.onFill : AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Navigation rail for wide windows (Stremio style).
///
/// Every destination, and the sign-out action, always shows its name: beside
/// the icon when [extended], under it otherwise.
class IconRail extends StatelessWidget {
  /// Creates the rail.
  const new({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.onLogout,
    this.onHelp,
    this.onUpdates,
    this.onEditAccount,
    this.onBackup,
    this.updatesPending = false,
    this.extended = false,
    super.key,
  });

  /// Entries to show.
  final List<NavItem> items;

  /// Currently selected index.
  final int selectedIndex;

  /// Called with the tapped index.
  final ValueChanged<int> onSelected;

  /// Called when the sign-out button is pressed.
  final VoidCallback onLogout;

  /// Called when the help entry is pressed, when there is one.
  final VoidCallback? onHelp;

  /// Called when the updates entry is pressed, when there is one.
  final VoidCallback? onUpdates;

  /// Called when the edit account entry is pressed, when there is one.
  final VoidCallback? onEditAccount;

  /// Called when the backup entry is pressed, when there is one.
  final VoidCallback? onBackup;

  /// Whether an update is waiting, shown as a dot on the entry.
  final bool updatesPending;

  /// Whether labels sit beside the icons (wide window) or under them.
  final bool extended;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Collapsed, the longest label fits in one line.
      width: extended ? 220 : 96,
      color: AppColors.surface,
      child: SafeArea(
        // On a short window (a phone on its side) the rail scrolls rather
        // than overflowing; otherwise sign-out stays pinned at the bottom.
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(child: _column()),
            ),
          ),
        ),
      ),
    );
  }

  Widget _column() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 4),
      child: Column(
        children: [
          const SizedBox(height: 16),
          if (extended)
            const Row(
              children: [
                SizedBox(width: 8),
                StreamoraLogo(size: 32),
                SizedBox(width: 10),
                Text(
                  'Streamore',
                  style: TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            )
          else
            const StreamoraLogo(size: 36),
          const SizedBox(height: 24),
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _RailButton(
                buttonKey: Key('nav-${items[i].id}'),
                label: items[i].label,
                icon: i == selectedIndex
                    ? items[i].selectedIcon
                    : items[i].icon,
                selected: i == selectedIndex,
                extended: extended,
                onTap: () => onSelected(i),
              ),
            ),
          const Spacer(),
          if (onHelp != null)
            _RailButton(
              buttonKey: const Key('help'),
              label: 'Ayuda',
              icon: Icons.help_outline,
              selected: false,
              extended: extended,
              onTap: onHelp!,
            ),
          if (onUpdates != null)
            _RailButton(
              buttonKey: const Key('updates'),
              label: 'Actualizaciones',
              icon: Icons.system_update_alt,
              selected: false,
              extended: extended,
              badge: updatesPending,
              onTap: onUpdates!,
            ),
          if (onEditAccount != null)
            _RailButton(
              buttonKey: const Key('edit-account'),
              label: 'Editar cuenta',
              icon: Icons.manage_accounts_outlined,
              selected: false,
              extended: extended,
              onTap: onEditAccount!,
            ),
          if (onBackup != null)
            _RailButton(
              buttonKey: const Key('backup'),
              label: 'Sincronizar y copia',
              icon: Icons.sync,
              selected: false,
              extended: extended,
              onTap: onBackup!,
            ),
          _RailButton(
            buttonKey: const Key('logout'),
            label: 'Cerrar sesión',
            icon: Icons.logout,
            selected: false,
            extended: extended,
            onTap: onLogout,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  const new({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.extended,
    required this.onTap,
    this.badge = false,
  });

  /// Key of the tappable itself, so tests can see it take focus.
  final Key buttonKey;

  final String label;
  final IconData icon;
  final bool selected;
  final bool extended;
  final VoidCallback onTap;

  /// Whether a pending dot sits on the icon.
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon, color: selected ? AppColors.onFill : AppColors.textMuted),
        if (badge)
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
    );
    final text = Text(
      label,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: extended ? TextAlign.start : TextAlign.center,
      style: TextStyle(
        color: selected ? AppColors.onFill : AppColors.textMuted,
        fontSize: extended ? 14 : 11,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
    return FocusRing(
      borderRadius: AppRadii.medium,
      child: InkWell(
        key: buttonKey,
        // The selected section is where a remote starts: without an
        // initial focus a television shows no cursor at all.
        autofocus: selected,
        borderRadius: BorderRadius.circular(AppRadii.medium),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          constraints: BoxConstraints(minHeight: extended ? 52 : 64),
          padding: EdgeInsets.symmetric(
            horizontal: extended ? 16 : 2,
            vertical: extended ? 8 : 6,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.fill : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.medium),
          ),
          child: extended
              ? Row(
                  children: [
                    iconWidget,
                    const SizedBox(width: 14),
                    Expanded(child: text),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [iconWidget, const SizedBox(height: 4), text],
                ),
        ),
      ),
    );
  }
}
