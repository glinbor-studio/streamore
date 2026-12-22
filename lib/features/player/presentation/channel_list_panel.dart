import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/adaptive_sheet.dart';
import 'package:streamora/shared/widgets/artwork.dart';
import 'package:streamora/shared/widgets/side_panel.dart';

/// Height of one channel row, for scrolling the current one into view.
const double _rowExtent = 68;

/// Opens the channel list the user zaps through, current one checked.
///
/// Same panel as the track picker: docked right on phones, centred
/// dialog on Windows. Rows follow the selector style of the app:
/// bordered card, accent fill and a check on the chosen one, with
/// room under the name for the EPG line that comes next.
Future<void> showChannelList(
  BuildContext context, {
  required List<PlaybackTarget> channels,
  required int currentId,
  required void Function(PlaybackTarget channel) onPick,
}) {
  Widget content(BuildContext panelContext) => ChannelListPanel(
    channels: channels,
    currentId: currentId,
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
    super.key,
  });

  /// Channels in zapping order.
  final List<PlaybackTarget> channels;

  /// Id of the channel playing now.
  final int currentId;

  /// Starts the picked channel.
  final void Function(PlaybackTarget channel) onPick;

  @override
  State<ChannelListPanel> createState() => _ChannelListPanelState();
}

class _ChannelListPanelState extends State<ChannelListPanel> {
  late final ScrollController _scroll = ScrollController(
    // Start on the current channel, a couple of rows from the top.
    initialScrollOffset: _initialOffset,
  );

  double get _initialOffset {
    final index = widget.channels.indexWhere(
      (c) => c.id == widget.currentId,
    );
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
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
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
                selected: channel.id == widget.currentId,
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
    required this.selected,
    required this.onTap,
    super.key,
  });

  final PlaybackTarget channel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        key: Key('channel-list-${channel.id}'),
        color: selected
            ? AppColors.accent.withValues(alpha: 0.18)
            : AppColors.surfaceHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected
                ? AppColors.accent
                : AppColors.text.withValues(alpha: 0.08),
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 36,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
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
                      // Quality today; the EPG line joins it next.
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
                  const Icon(Icons.check, size: 18, color: AppColors.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
