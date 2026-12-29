import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/adaptive_sheet.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/focus_ring.dart';
import 'package:streamora/shared/widgets/side_panel.dart';

/// Height of one channel row, for scrolling the current one into view.
/// The programme line is always reserved, guide or not, so rows do
/// not jump when the guide arrives.
const double _rowExtent = 86;

/// Opens the channel list the user zaps through, current one checked.
///
/// Same panel as the track picker: docked right on phones, centred
/// dialog on Windows. Rows follow the selector style of the app:
/// bordered card, accent fill and a check on the chosen one, with
/// the current programme of each channel under its name.
Future<void> showChannelList(
  BuildContext context, {
  required List<PlaybackTarget> channels,
  required int currentId,
  required void Function(PlaybackTarget channel) onPick,
  Map<int, EpgProgramme> programmes = const {},
  int? currentGroupId,
}) {
  Widget content(BuildContext panelContext) => ChannelListPanel(
    channels: channels,
    currentId: currentId,
    currentGroupId: currentGroupId,
    programmes: programmes,
    onPick: (channel) {
      Navigator.pop(panelContext);
      onPick(channel);
    },
  );
  return defaultTargetPlatform == TargetPlatform.windows
      ? showAdaptiveSheet(context, maxHeightFactor: 0.8, builder: content)
      : showSidePanel(context, builder: content);
}

/// The channel rows themselves, split out so screenshots can render
/// the panel without a live player.
class ChannelListPanel extends StatefulWidget {
  /// Creates the panel for [channels] with [currentId] playing.
  const new({
    required this.channels,
    required this.currentId,
    required this.onPick,
    this.programmes = const {},
    this.currentGroupId,
    super.key,
  });

  /// Channels in zapping order.
  final List<PlaybackTarget> channels;

  /// Id of the channel playing now.
  final int currentId;

  /// Group of the channel playing now. After a source failover the
  /// playing copy is not the list representative, but its group
  /// still marks the row as current.
  final int? currentGroupId;

  /// Whether [channel] is the one playing, by copy or by group.
  bool isCurrent(PlaybackTarget channel) =>
      channel.id == currentId ||
      (currentGroupId != null && channel.sourceGroupId == currentGroupId);

  /// Starts the picked channel.
  final void Function(PlaybackTarget channel) onPick;

  /// Programme running now per channel id, when the guide has one.
  final Map<int, EpgProgramme> programmes;

  @override
  State<ChannelListPanel> createState() => _ChannelListPanelState();
}

class _ChannelListPanelState extends State<ChannelListPanel> {
  late final ScrollController _scroll = ScrollController(
    // Start on the current channel, a couple of rows from the top.
    initialScrollOffset: _initialOffset,
  );

  double get _initialOffset {
    final index = widget.channels.indexWhere(widget.isCurrent);
    if (index < 3) return 0;
    return (index - 2) * _rowExtent;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            'Canales',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Flexible(
          child: ListView.builder(
            controller: _scroll,
            itemExtent: _rowExtent,
            padding: const EdgeInsets.only(bottom: 12),
            itemCount: widget.channels.length,
            itemBuilder: (context, i) {
              final channel = widget.channels[i];
              return _ChannelRow(
                channel: channel,
                programme: widget.programmes[channel.id],
                selected: widget.isCurrent(channel),
                onTap: () => widget.onPick(channel),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const new({
    required this.channel,
    required this.programme,
    required this.selected,
    required this.onTap,
  });

  final PlaybackTarget channel;
  final EpgProgramme? programme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: FocusRing(
        borderRadius: AppRadii.medium,
        child: Material(
          key: Key('channel-list-${channel.id}'),
          color: selected ? AppColors.selectedTint : AppColors.surfaceHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.medium),
            side: BorderSide(
              color: selected
                  ? AppColors.fill
                  : AppColors.text.withValues(alpha: 0.08),
              width: selected ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            autofocus: selected,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 36,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadii.medium),
                      child: Artwork(
                        title: channel.title,
                        imageUrl: channel.imageUrl,
                        showTitle: false,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          channel.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.text,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        // The programme line keeps its height even
                        // without guide data, like the channel cards.
                        SizedBox(
                          height: 16,
                          child: programme == null
                              ? null
                              : Text(
                                  programme!.cardLine,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                        ),
                        if (channel.subtitle case final quality?)
                          Text(
                            quality,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check, size: 18, color: AppColors.fill),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
