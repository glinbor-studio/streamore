import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/adaptive_sheet.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';
import 'package:streamora/shared/widgets/side_panel.dart';

/// Opens the guide of the watched channel: now, next and upcoming.
///
/// Same panel as the channel list and the track picker: docked right
/// on phones, centred dialog on Windows. Rows follow the selector
/// style of the app (blue, bordered card, check on the programme
/// running now, with its progress under the description).
Future<void> showEpgGuide(
  BuildContext context, {
  required String channelTitle,
  required List<EpgProgramme> schedule,
  required DateTime now,
}) {
  Widget content(BuildContext panelContext) =>
      EpgGuidePanel(channelTitle: channelTitle, schedule: schedule, now: now);
  return defaultTargetPlatform == TargetPlatform.windows
      ? showAdaptiveSheet(context, maxHeightFactor: 0.8, builder: content)
      : showSidePanel(context, builder: content);
}

/// The guide rows themselves, split out so screenshots can render the
/// panel without a live player.
class EpgGuidePanel extends StatelessWidget {
  /// Creates the panel for [channelTitle] from its [schedule] (now,
  /// next and upcoming, in start order) painted against [now].
  const new({
    required this.channelTitle,
    required this.schedule,
    required this.now,
    super.key,
  });

  /// Clean name of the watched channel.
  final String channelTitle;

  /// Now, next and upcoming programmes; empty without guide data.
  final List<EpgProgramme> schedule;

  /// Instant the current programme and its progress paint against.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    // Now, next and a handful of upcoming: the whole 48 hours of the
    // XMLTV guide would bury the programmes that matter tonight.
    final rows = schedule.take(9).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectorSheetHeader(title: 'Guía · $channelTitle'),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            itemCount: rows.isEmpty ? 1 : rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) =>
                rows.isEmpty ? _emptyRow() : _row(rows[i], i),
          ),
        ),
      ],
    );
  }

  Widget _emptyRow() => SelectorTile(
    label: 'Sin guía para este canal',
    enabled: false,
    onTap: () {},
  );

  Widget _row(EpgProgramme programme, int index) {
    final isCurrent = programme.isOnAt(now);
    final when = isCurrent
        ? 'Ahora · ${programme.rangeLine}'
        : index == 0 || schedule[index - 1].isOnAt(now)
        ? 'Después · ${programme.rangeLine}'
        : programme.rangeLine;
    // The description rides on now and next; upcoming rows stay one
    // line each so the list keeps scanning like the other selectors.
    final description = index < 2 ? programme.description?.trim() : null;
    return SelectorTile(
      autofocus: isCurrent || index == 0,
      key: Key('epg-guide-$index'),
      label: programme.title,
      subtitle: [
        when,
        if (description != null && description.isNotEmpty) description,
      ].join('\n'),
      subtitleMaxLines: 4,
      selected: isCurrent,
      onTap: () {},
      footer: isCurrent
          ? LinearProgressIndicator(
              key: const Key('epg-guide-progress'),
              value: programme.progressAt(now),
              minHeight: 3,
              borderRadius: BorderRadius.circular(2),
              backgroundColor: AppColors.text.withValues(alpha: 0.12),
              valueColor: const AlwaysStoppedAnimation(AppColors.accent),
            )
          : null,
    );
  }
}
