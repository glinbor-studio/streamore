import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/widgets/adaptive_sheet.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';
import 'package:streamora/shared/widgets/side_panel.dart';

/// Spanish names of the languages tracks usually come in, keyed by their
/// ISO 639-1 and 639-2 codes.
const Map<String, String> _languageNames = {
  'es': 'Español',
  'spa': 'Español',
  'en': 'Inglés',
  'eng': 'Inglés',
  'fr': 'Francés',
  'fra': 'Francés',
  'fre': 'Francés',
  'de': 'Alemán',
  'deu': 'Alemán',
  'ger': 'Alemán',
  'it': 'Italiano',
  'ita': 'Italiano',
  'pt': 'Portugués',
  'por': 'Portugués',
  'ca': 'Catalán',
  'cat': 'Catalán',
  'eu': 'Euskera',
  'eus': 'Euskera',
  'baq': 'Euskera',
  'gl': 'Gallego',
  'glg': 'Gallego',
  'ja': 'Japonés',
  'jpn': 'Japonés',
  'ko': 'Coreano',
  'kor': 'Coreano',
  'zh': 'Chino',
  'zho': 'Chino',
  'chi': 'Chino',
  'ru': 'Ruso',
  'rus': 'Ruso',
  'ar': 'Árabe',
  'ara': 'Árabe',
  'nl': 'Neerlandés',
  'nld': 'Neerlandés',
  'dut': 'Neerlandés',
  'pl': 'Polaco',
  'pol': 'Polaco',
  'tr': 'Turco',
  'tur': 'Turco',
  'hi': 'Hindi',
  'hin': 'Hindi',
};

/// Language name for a track language code, or null when there is none.
String? _languageName(String? code) {
  final value = code?.trim().toLowerCase();
  if (value == null || value.isEmpty || value == 'und') return null;
  return _languageNames[value] ?? value.toUpperCase();
}

String _baseLabel(({String? title, String? language}) track, String fallback) {
  final title = track.title?.trim() ?? '';
  final language = _languageName(track.language);
  if (title.isEmpty) return language ?? fallback;
  if (language == null ||
      title.toLowerCase().contains(language.toLowerCase())) {
    return title;
  }
  return '$title · $language';
}

/// Readable names for a list of audio or subtitle tracks.
///
/// Shows the language in Spanish next to a descriptive title ("Forzados ·
/// Español"). Tracks that would otherwise look the same get their [details]
/// (channel layout and codec, or subtitle format) when those tell them apart,
/// and a number when they do not.
List<String> trackLabels(
  List<({String? title, String? language})> tracks, {
  required String fallback,
  List<String?>? details,
}) {
  final base = [for (final track in tracks) _baseLabel(track, fallback)];
  final indexes = <String, List<int>>{};
  for (final (i, label) in base.indexed) {
    indexes.putIfAbsent(label, () => []).add(i);
  }
  final result = List<String>.of(base);
  for (final entry in indexes.entries) {
    final group = entry.value;
    if (group.length < 2) continue;
    final texts = [for (final i in group) details?[i]?.trim()];
    final distinct =
        texts.every((t) => t != null && t.isNotEmpty) &&
        texts.toSet().length == texts.length;
    for (final (n, i) in group.indexed) {
      result[i] = distinct
          ? '${entry.key} · ${texts[n]}'
          : '${entry.key} (${n + 1})';
    }
  }
  return result;
}

/// Name of a subtitle format for the track list, or null when unknown.
String? subtitleCodecName(String? codec) {
  final value = codec?.trim().toLowerCase();
  if (value == null || value.isEmpty) return null;
  return switch (value) {
    'subrip' || 'srt' => 'SRT',
    'ass' || 'ssa' => 'ASS',
    'webvtt' => 'WebVTT',
    'hdmv_pgs_subtitle' || 'pgs' => 'PGS',
    'dvd_subtitle' => 'VobSub',
    _ => value.toUpperCase(),
  };
}

/// Channel layout and codec of an audio track ("5.1 · AC3"), or null when
/// neither is known.
String? audioDetail({required String? codec, required int? channels}) {
  final layout = switch (channels) {
    null || 0 => null,
    1 => 'Mono',
    2 => 'Estéreo',
    6 => '5.1',
    8 => '7.1',
    final n => '$n canales',
  };
  final name = codec?.trim().toUpperCase();
  final parts = [?layout, if (name != null && name.isNotEmpty) name];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Id of the track that is really playing.
///
/// When the player is on automatic selection ([current] is `auto`), the
/// track mpv picked ([resolved]) is the active one; [resolved] is null when
/// it could not be read.
String? activeTrackId({required String current, required String? resolved}) =>
    current == 'auto' ? resolved : current;

/// One row of the track picker.
@immutable
class TrackPickerOption {
  /// Creates an option.
  const new({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  /// Text shown in the row.
  final String label;

  /// Whether this is the track in use.
  final bool selected;

  /// Applies the choice; the sheet closes once it completes.
  final Future<void> Function() onSelected;
}

/// Opens the themed picker used for audio and subtitle tracks.
///
/// [emptyMessage] is shown only when there are no [options].
Future<void> showTrackPicker(
  BuildContext context, {
  required String title,
  required List<TrackPickerOption> options,
  String? emptyMessage,
}) {
  Widget content(BuildContext sheetContext) {
    return SafeArea(
      // The sheet is narrower than the screen, so a cutout inset on the sides
      // would only push the tiles in and leave them short of the edge.
      left: false,
      right: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectorSheetHeader(title: title),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              itemCount: options.isEmpty && emptyMessage != null
                  ? 1
                  : options.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                if (options.isEmpty) {
                  return SelectorTile(
                    label: emptyMessage!,
                    enabled: false,
                    onTap: () {},
                  );
                }
                final option = options[i];
                return SelectorTile(
                  autofocus: option.selected,
                  label: option.label,
                  selected: option.selected,
                  onTap: () async {
                    await option.onSelected();
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Windows keeps the centred dialog; phones dock a panel to the right.
  return defaultTargetPlatform == TargetPlatform.windows
      ? showAdaptiveSheet(context, maxHeightFactor: 0.7, builder: content)
      : showSidePanel(context, builder: content);
}
