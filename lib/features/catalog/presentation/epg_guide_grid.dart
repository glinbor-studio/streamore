import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/epg_grid.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// One row of the programme guide: a channel group, the copy that
/// represents it and the programmes of the first copy whose guide
/// covers now (or of the first copy with any guide).
typedef EpgGuideRow = ({
  CopyGroup<LiveChannel> group,
  LiveChannel channel,
  List<EpgProgramme> programmes,
});

/// Full programme guide of Live TV: channels in rows, time in
/// columns, blocks as wide as each programme lasts.
///
/// The timeline spans 48 hours from two hours before now; rows are
/// built lazily, so a category with thousands of channels only
/// builds the visible ones. The channel column and the time header
/// stay fixed while the grid scrolls under them.
class EpgGuideGrid extends StatefulWidget {
  /// Creates the guide for [rows], already filtered by category,
  /// hidden categories and search.
  const new({
    required this.rows,
    required this.now,
    required this.guideLoaded,
    required this.onWatch,
    required this.onBackToChannels,
    this.emptyMessage = 'Ningún canal coincide con tu búsqueda.',
    this.isReminded,
    this.onToggleReminder,
    this.reminderCount = 0,
    this.onShowReminders,
    super.key,
  });

  /// Channels to show, in visible order.
  final List<EpgGuideRow> rows;

  /// Instant the guide paints against; moves every minute.
  final DateTime now;

  /// Whether the guide download has settled. While it has not, an
  /// empty guide reads as loading instead of blaming the provider.
  final bool guideLoaded;

  /// Plays the channel of a row.
  final void Function(EpgGuideRow row) onWatch;

  /// Returns to the channel grid, from the empty state.
  final VoidCallback onBackToChannels;

  /// Message when the filter leaves no channel at all.
  final String emptyMessage;

  /// Whether a programme has a reminder.
  final bool Function(EpgGuideRow row, EpgProgramme programme)? isReminded;

  /// Adds or removes the reminder of a future programme; null hides
  /// the option.
  final void Function(EpgGuideRow row, EpgProgramme programme)?
  onToggleReminder;

  /// Pending reminders, for the toolbar button.
  final int reminderCount;

  /// Opens the list of pending reminders.
  final VoidCallback? onShowReminders;

  @override
  State<EpgGuideGrid> createState() => _EpgGuideGridState();
}

class _EpgGuideGridState extends State<EpgGuideGrid> {
  static const _rowHeight = 64.0;
  static const _timeline = Duration(hours: 48);

  final _gridHorizontal = ScrollController();
  final _headerHorizontal = ScrollController();
  final _gridVertical = ScrollController();
  final _channelVertical = ScrollController();
  final _focusNodes = <String, FocusNode>{};

  late final DateTime _origin;
  bool _syncing = false;
  bool _placed = false;
  double _offset = 0;

  /// Width of a minute when [_offset] was taken.
  double _pxPerMinute = 0;

  /// The timeline left the screen (empty state) and comes back at
  /// offset 0 unless put back.
  bool _detached = false;

  @override
  void initState() {
    super.initState();
    _origin = epgGridOrigin(widget.now);
    _gridHorizontal.addListener(_onGridHorizontal);
    _gridVertical.addListener(() => _syncVertical(_gridVertical));
    _channelVertical.addListener(() => _syncVertical(_channelVertical));
  }

  @override
  void dispose() {
    _gridHorizontal.dispose();
    _headerHorizontal.dispose();
    _gridVertical.dispose();
    _channelVertical.dispose();
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _onGridHorizontal() {
    if (!_gridHorizontal.hasClients) return;
    final offset = _gridHorizontal.offset;
    if (_headerHorizontal.hasClients &&
        (_headerHorizontal.offset - offset).abs() > 0.5) {
      _headerHorizontal.jumpTo(offset);
    }
    // The day label, the titles of programmes under way and the
    // sticky «Sin guía» blocks follow the window; rebuild only when
    // the visible minute changes.
    if ((offset - _offset).abs() > 2) {
      setState(() => _offset = offset);
    }
  }

  void _syncVertical(ScrollController source) {
    if (_syncing || !source.hasClients) return;
    final target = source == _gridVertical ? _channelVertical : _gridVertical;
    if (!target.hasClients) return;
    if ((target.offset - source.offset).abs() <= 0.5) return;
    _syncing = true;
    target.jumpTo(source.offset);
    _syncing = false;
  }

  FocusNode _nodeFor(String key) => _focusNodes.putIfAbsent(key, FocusNode.new);

  double _xOf(DateTime instant, double pxPerMinute) =>
      instant.difference(_origin).inMinutes * pxPerMinute;

  void _jumpTo(DateTime start, double pxPerMinute, {bool animate = true}) {
    if (!_gridHorizontal.hasClients) return;
    final target = _xOf(
      start,
      pxPerMinute,
    ).clamp(0.0, _gridHorizontal.position.maxScrollExtent);
    if (animate) {
      _gridHorizontal.animateTo(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      _gridHorizontal.jumpTo(target);
    }
  }

  /// Keeps a focused block on screen: the grid follows the focus,
  /// never the other way round.
  void _ensureBlockVisible(
    int rowIndex,
    double left,
    double width,
    double pxPerMinute,
  ) {
    if (_gridHorizontal.hasClients) {
      final view = _gridHorizontal.position.viewportDimension;
      final offset = _gridHorizontal.offset;
      double? target;
      if (left < offset + 8) {
        target = left - 8;
      } else if (left + width > offset + view - 8) {
        target = left + width - view + 8;
      }
      if (target != null) {
        _gridHorizontal.animateTo(
          target.clamp(0.0, _gridHorizontal.position.maxScrollExtent),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    }
    if (_gridVertical.hasClients) {
      final view = _gridVertical.position.viewportDimension;
      final top = rowIndex * _rowHeight;
      final offset = _gridVertical.offset;
      double? target;
      if (top < offset) {
        target = top;
      } else if (top + _rowHeight > offset + view) {
        target = top + _rowHeight - view;
      }
      if (target != null) {
        _gridVertical.animateTo(
          target.clamp(0.0, _gridVertical.position.maxScrollExtent),
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  Future<void> _openDetail(EpgGuideRow row, EpgProgramme programme) async {
    final canRemind =
        widget.onToggleReminder != null && programme.start.isAfter(widget.now);
    final action = await showEpgProgrammeDetail(
      context,
      channel: row.channel,
      programme: programme,
      now: widget.now,
      reminded: canRemind ? _isReminded(row, programme) : null,
    );
    if (!mounted) return;
    // Focus returns to the block the detail was opened from, so the
    // remote walk continues where it left off.
    final key = _blockKey(row, programme);
    _focusNodes[key]?.requestFocus();
    switch (action) {
      case EpgDetailAction.watch:
        widget.onWatch(row);
      case EpgDetailAction.toggleReminder:
        widget.onToggleReminder?.call(row, programme);
      case null:
    }
  }

  bool _isReminded(EpgGuideRow row, EpgProgramme programme) =>
      widget.isReminded?.call(row, programme) ?? false;

  String _blockKey(EpgGuideRow row, EpgProgramme programme) =>
      'epg-block-${row.channel.id}-${programme.start.millisecondsSinceEpoch}';

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final hasGuide = rows.any((row) => row.programmes.isNotEmpty);
    if (rows.isEmpty || !hasGuide) _detached = _placed;
    if (rows.isEmpty) {
      return EmptyView(icon: Icons.search_off, message: widget.emptyMessage);
    }
    if (!hasGuide) {
      if (!widget.guideLoaded) {
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                'Cargando guía…',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ],
          ),
        );
      }
      return EmptyView(
        key: const Key('epg-empty'),
        icon: Icons.calendar_view_day_outlined,
        message: 'Tu proveedor no trae guía para estos canales.',
        actionLabel: 'Ver canales',
        onAction: widget.onBackToChannels,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < desktopBreakpoint;
        final channelWidth = compact ? 64.0 : 184.0;
        final timelineWidth = constraints.maxWidth - channelWidth;
        // Mobile portrait fits about two hours; wider screens about
        // three, never so stretched that a half hour swallows a row.
        final pxPerMinute = (timelineWidth / (compact ? 120 : 180)).clamp(
          2.0,
          4.5,
        );
        final totalWidth = _timeline.inMinutes * pxPerMinute;
        if (!_placed) {
          _placed = true;
          _pxPerMinute = pxPerMinute;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _jumpTo(
              epgGridInitialStart(widget.now),
              pxPerMinute,
              animate: false,
            );
          });
        } else if (_detached || pxPerMinute != _pxPerMinute) {
          // Keep the hour on the left, not the pixels: a resize changes
          // the width of a minute, and the timeline comes back at 0
          // after the empty state.
          final keep = _origin.add(
            Duration(minutes: (_offset / _pxPerMinute).round()),
          );
          _detached = false;
          _pxPerMinute = pxPerMinute;
          _offset = _xOf(keep, pxPerMinute);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _jumpTo(keep, pxPerMinute, animate: false),
          );
        }
        final visibleStart = _origin.add(
          Duration(minutes: (_offset / pxPerMinute).round()),
        );
        return Column(
          key: const Key('epg-guide-grid'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _toolbar(context, visibleStart, pxPerMinute, compact: compact),
            _timeHeader(channelWidth, totalWidth, pxPerMinute),
            Expanded(
              child: ScrollConfiguration(
                // Mouse drag scrolls the timeline on Windows too,
                // not only touch and the remote.
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                    PointerDeviceKind.stylus,
                  },
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: channelWidth,
                      child: ListView.builder(
                        controller: _channelVertical,
                        itemExtent: _rowHeight,
                        padding: const EdgeInsets.only(
                          bottom: shellBottomPadding,
                        ),
                        itemCount: rows.length,
                        itemBuilder: (context, i) =>
                            _channelCell(rows[i], compact: compact),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _gridHorizontal,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: totalWidth,
                          child: ListView.builder(
                            controller: _gridVertical,
                            itemExtent: _rowHeight,
                            padding: const EdgeInsets.only(
                              bottom: shellBottomPadding,
                            ),
                            itemCount: rows.length,
                            itemBuilder: (context, i) => _programmeRow(
                              i,
                              rows[i],
                              pxPerMinute,
                              totalWidth,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _toolbar(
    BuildContext context,
    DateTime visibleStart,
    double pxPerMinute, {
    required bool compact,
  }) {
    Widget jump(String key, String label, DateTime start) {
      final button = OutlinedButton(
        clipBehavior: Clip.none,
        key: Key(key),
        onPressed: () => _jumpTo(start, pxPerMinute),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
      return compact ? Expanded(child: button) : button;
    }

    final tonight = epgTonightStart(widget.now);
    final buttons = [
      jump('epg-jump-now', 'Ahora', epgGridInitialStart(widget.now)),
      // Once it has started, this jump would go back in time.
      if (widget.now.isBefore(tonight)) ...[
        const SizedBox(width: 8),
        jump('epg-jump-tonight', 'Esta noche', tonight),
      ],
      const SizedBox(width: 8),
      jump('epg-jump-tomorrow', 'Mañana', epgTomorrowStart(widget.now)),
      if (widget.reminderCount > 0) ...[
        const SizedBox(width: 8),
        Tooltip(
          message: 'Recordatorios',
          child: OutlinedButton.icon(
            clipBehavior: Clip.none,
            key: const Key('epg-reminders'),
            onPressed: widget.onShowReminders,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(
              Icons.notifications_active,
              size: 18,
              color: AppColors.accent,
            ),
            label: Text('${widget.reminderCount}'),
          ),
        ),
      ],
    ];
    final day = Text(
      epgGridDayLabel(visibleStart, widget.now),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontWeight: FontWeight.w700),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                day,
                const SizedBox(height: 8),
                Row(children: buttons),
              ],
            )
          // The day goes last: its width changes while scrolling and
          // would push the buttons around.
          : Row(
              children: [
                ...buttons,
                const SizedBox(width: 16),
                Expanded(child: day),
              ],
            ),
    );
  }

  Widget _timeHeader(
    double channelWidth,
    double totalWidth,
    double pxPerMinute,
  ) {
    final labels = <Widget>[];
    for (var minutes = 0; minutes <= _timeline.inMinutes; minutes += 30) {
      final instant = _origin.add(Duration(minutes: minutes));
      final local = instant.toLocal();
      final label =
          '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
      labels.addAll([
        Positioned(
          left: minutes * pxPerMinute + 6,
          top: 6,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Positioned(
          left: minutes * pxPerMinute,
          top: 0,
          bottom: 0,
          child: Container(
            width: 1,
            color: AppColors.text.withValues(alpha: 0.08),
          ),
        ),
      ]);
    }
    labels.add(
      Positioned(
        key: const Key('epg-now-marker'),
        left: _xOf(widget.now, pxPerMinute) - 10,
        top: 15,
        child: const Icon(
          Icons.arrow_drop_down,
          size: 20,
          color: AppColors.live,
          semanticLabel: 'Ahora',
        ),
      ),
    );
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          SizedBox(width: channelWidth),
          Expanded(
            child: SingleChildScrollView(
              controller: _headerHorizontal,
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              child: SizedBox(
                width: totalWidth,
                child: Stack(children: labels),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _channelCell(EpgGuideRow row, {required bool compact}) {
    final channel = row.channel;
    final logo = channel.logoUrl;
    final hasLogo = logo != null && logo.isNotEmpty;
    final title = cleanTitle(channel.title);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 3, 4, 3),
      child: FocusRing(
        borderRadius: AppRadii.medium,
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.medium),
            side: BorderSide(color: AppColors.text.withValues(alpha: 0.08)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('epg-channel-${channel.id}'),
            focusNode: _nodeFor('epg-channel-${channel.id}'),
            onTap: () => widget.onWatch(row),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: compact ? 36 : 44,
                    height: 36,
                    child: hasLogo
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(
                                AppRadii.medium,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Artwork(
                                title: title,
                                imageUrl: logo,
                                showTitle: false,
                                fit: BoxFit.contain,
                                missing: compact ? _cellName(title) : null,
                              ),
                            ),
                          )
                        : compact
                        ? _cellName(title)
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(
                              AppRadii.medium,
                            ),
                            child: Artwork(title: title, showTitle: false),
                          ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Name of a channel without a logo where the column only fits one.
  /// It covers the whole cell, wider than the logo it stands in for.
  Widget _cellName(String title) => OverflowBox(
    maxWidth: 50,
    maxHeight: 54,
    child: ColoredBox(
      color: AppColors.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 54),
              child: Text(
                title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textWidthBasis: TextWidthBasis.longestLine,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  height: 1.15,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _programmeRow(
    int rowIndex,
    EpgGuideRow row,
    double pxPerMinute,
    double totalWidth,
  ) {
    if (row.programmes.isEmpty) {
      // Sticky at the visible window, so «Sin guía» is readable
      // wherever the timeline has scrolled to.
      return Stack(
        children: [
          Positioned(
            left: _offset + 6,
            top: 3,
            bottom: 3,
            width: 150,
            child: _block(
              rowIndex: rowIndex,
              row: row,
              key: 'epg-no-guide-${row.channel.id}',
              left: _offset + 6,
              width: 150,
              pxPerMinute: pxPerMinute,
              title: 'Sin guía',
              subtitle: null,
              phase: null,
              progress: null,
              onTap: () => widget.onWatch(row),
            ),
          ),
        ],
      );
    }
    final blocks = epgGridBlocks(
      row.programmes,
      windowStart: _origin,
      windowEnd: _origin.add(_timeline),
    );
    return Stack(
      children: [
        for (final block in blocks)
          Positioned(
            left: block.startOffset.inMinutes * pxPerMinute,
            top: 3,
            bottom: 3,
            width: block.duration.inMinutes * pxPerMinute,
            child: _block(
              rowIndex: rowIndex,
              row: row,
              key: _blockKey(row, block.programme),
              left: block.startOffset.inMinutes * pxPerMinute,
              width: block.duration.inMinutes * pxPerMinute,
              pxPerMinute: pxPerMinute,
              title: block.programme.title,
              subtitle: block.programme.rangeLine,
              phase: epgProgrammePhase(block.programme, widget.now),
              reminded: _isReminded(row, block.programme),
              progress: block.programme.isOnAt(widget.now)
                  ? block.programme.progressAt(widget.now)
                  : null,
              onTap: () => block.programme.isOnAt(widget.now)
                  ? widget.onWatch(row)
                  : unawaited(_openDetail(row, block.programme)),
            ),
          ),
      ],
    );
  }

  Widget _block({
    required int rowIndex,
    required EpgGuideRow row,
    required String key,
    required double left,
    required double width,
    required double pxPerMinute,
    required String title,
    required String? subtitle,
    required EpgProgrammePhase? phase,
    required double? progress,
    required VoidCallback onTap,
    bool reminded = false,
  }) {
    final current = phase == EpgProgrammePhase.current;
    final past = phase == EpgProgrammePhase.past;
    final showBell = reminded && width >= 48;
    // A block that starts before the window keeps its text at the
    // edge, until too little of it is left to read anything.
    final hidden = (_offset - left).clamp(0.0, math.max(0.0, width - 64));
    final textWidth = width - hidden;
    // A very short programme keeps its margins small, so a few letters
    // of the title show instead of an empty box.
    final narrow = width < 64;
    final block = Padding(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 1 : 2),
      child: FocusRing(
        borderRadius: AppRadii.medium,
        child: Material(
          color: current ? AppColors.surfaceHigh : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.medium),
            side: BorderSide(color: AppColors.text.withValues(alpha: 0.08)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key(key),
            focusNode: _nodeFor(key),
            onFocusChange: (focused) {
              if (!focused) return;
              _ensureBlockVisible(rowIndex, left, width, pxPerMinute);
            },
            onTap: onTap,
            child: Stack(
              children: [
                Padding(
                  // The bell keeps its corner free of text.
                  padding: EdgeInsets.fromLTRB(
                    hidden + (narrow ? 3 : 10),
                    7,
                    showBell ? 24 : (narrow ? 3 : 8),
                    7,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        maxLines: subtitle == null || textWidth < 110 ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: current
                              ? FontWeight.w700
                              : FontWeight.w600,
                          fontSize: 13,
                          color: past ? AppColors.textMuted : AppColors.text,
                        ),
                      ),
                      if (subtitle != null && textWidth >= 110)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                if (showBell)
                  const Positioned(
                    top: 6,
                    right: 6,
                    child: Icon(
                      Icons.notifications_active,
                      size: 14,
                      color: AppColors.accent,
                      semanticLabel: 'Con recordatorio',
                    ),
                  ),
                if (progress != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.04, 1.0),
                      minHeight: 4,
                      backgroundColor: AppColors.outline,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    // Too narrow for the time, and maybe for the title: the mouse
    // shows both.
    if (textWidth >= 110) return block;
    return Tooltip(
      message: subtitle == null ? title : '$title · $subtitle',
      child: block,
    );
  }
}

/// What was picked in the programme detail.
enum EpgDetailAction {
  /// Play the channel.
  watch,

  /// Add the reminder, or remove the one it has.
  toggleReminder,
}

/// Programme detail: bottom sheet on mobile, dialog on wide
/// screens. Returns the picked action, or null when it was closed.
/// The reminder option only shows when [reminded] is not null.
Future<EpgDetailAction?> showEpgProgrammeDetail(
  BuildContext context, {
  required LiveChannel channel,
  required EpgProgramme programme,
  required DateTime now,
  bool? reminded,
}) {
  final compact = MediaQuery.sizeOf(context).width < desktopBreakpoint;
  final content = _ProgrammeDetail(
    channel: channel,
    programme: programme,
    now: now,
    reminded: reminded,
  );
  if (compact) {
    return showModalBottomSheet<EpgDetailAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(child: content),
    );
  }
  return showDialog<EpgDetailAction>(
    context: context,
    builder: (context) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: content,
      ),
    ),
  );
}

class _ProgrammeDetail extends StatelessWidget {
  const new({
    required this.channel,
    required this.programme,
    required this.now,
    required this.reminded,
  });

  final LiveChannel channel;
  final EpgProgramme programme;
  final DateTime now;
  final bool? reminded;

  @override
  Widget build(BuildContext context) {
    final description = programme.description?.trim();
    final current = programme.isOnAt(now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  cleanTitle(channel.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                key: const Key('epg-detail-close'),
                tooltip: 'Cerrar',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          Text(
            programme.title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            '${epgGridDayLabel(programme.start, now)} · '
            '${programme.rangeLine} · '
            '${epgDurationLabel(programme.end.difference(programme.start))}',
            style: const TextStyle(color: AppColors.textMuted),
          ),
          if (current) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: programme.progressAt(now).clamp(0.04, 1.0),
              minHeight: 5,
              backgroundColor: AppColors.surfaceHigh,
            ),
          ],
          if (description != null && description.isNotEmpty) ...[
            const SizedBox(height: 12),
            Flexible(child: SingleChildScrollView(child: Text(description))),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            key: const Key('epg-detail-watch'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(EpgDetailAction.watch),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Ver canal'),
          ),
          if (reminded case final reminded?) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              clipBehavior: Clip.none,
              key: const Key('epg-detail-reminder'),
              onPressed: () =>
                  Navigator.of(context).pop(EpgDetailAction.toggleReminder),
              icon: Icon(
                reminded
                    ? Icons.notifications_off_outlined
                    : Icons.notifications_outlined,
              ),
              label: Text(reminded ? 'Quitar recordatorio' : 'Recordar'),
            ),
          ],
        ],
      ),
    );
  }
}
