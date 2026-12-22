import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/player/presentation/track_picker_sheet.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';

Future<void> _open(
  WidgetTester tester,
  List<TrackPickerOption> options, {
  String? emptyMessage,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark(),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showTrackPicker(
            context,
            title: 'Audio',
            options: options,
            emptyMessage: emptyMessage,
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  group('trackLabels', () {
    test('names the language instead of showing the code', () {
      expect(
        trackLabels([
          (title: null, language: 'spa'),
          (title: null, language: 'eng'),
        ], fallback: 'Audio'),
        ['Español', 'Inglés'],
      );
    });

    test('understands two-letter and alternative codes', () {
      expect(
        trackLabels([
          (title: null, language: 'es'),
          (title: null, language: 'fre'),
        ], fallback: 'Audio'),
        ['Español', 'Francés'],
      );
    });

    test('keeps a descriptive title next to the language', () {
      expect(
        trackLabels([
          (title: 'Forzados', language: 'spa'),
          (title: 'SDH', language: 'eng'),
        ], fallback: 'Subtítulo'),
        ['Forzados · Español', 'SDH · Inglés'],
      );
    });

    test('does not repeat the language when the title already says it', () {
      expect(
        trackLabels([(title: 'Español', language: 'spa')], fallback: 'Audio'),
        ['Español'],
      );
    });

    test('numbers tracks that would look identical', () {
      expect(
        trackLabels([
          (title: null, language: 'spa'),
          (title: null, language: 'eng'),
          (title: null, language: 'spa'),
        ], fallback: 'Audio'),
        ['Español (1)', 'Inglés', 'Español (2)'],
      );
    });

    test('tells identical tracks apart by their details when they differ', () {
      expect(
        trackLabels(
          [
            (title: null, language: 'spa'),
            (title: null, language: 'spa'),
            (title: null, language: 'eng'),
          ],
          fallback: 'Audio',
          details: ['5.1 · AC3', 'Estéreo · AAC', '5.1 · AC3'],
        ),
        ['Español · 5.1 · AC3', 'Español · Estéreo · AAC', 'Inglés'],
      );
    });

    test('still numbers identical tracks whose details do not help', () {
      expect(
        trackLabels(
          [(title: null, language: 'spa'), (title: null, language: 'spa')],
          fallback: 'Audio',
          details: ['5.1 · AC3', '5.1 · AC3'],
        ),
        ['Español (1)', 'Español (2)'],
      );
      expect(
        trackLabels(
          [(title: null, language: 'spa'), (title: null, language: 'spa')],
          fallback: 'Audio',
          details: ['5.1 · AC3', null],
        ),
        ['Español (1)', 'Español (2)'],
      );
    });

    test('names the usual codecs and channel layouts', () {
      expect(subtitleCodecName('subrip'), 'SRT');
      expect(subtitleCodecName('hdmv_pgs_subtitle'), 'PGS');
      expect(subtitleCodecName('dvd_subtitle'), 'VobSub');
      expect(subtitleCodecName('mov_text'), 'MOV_TEXT');
      expect(subtitleCodecName(null), isNull);
      expect(audioDetail(codec: 'ac3', channels: 6), '5.1 · AC3');
      expect(audioDetail(codec: 'aac', channels: 2), 'Estéreo · AAC');
      expect(audioDetail(codec: null, channels: 1), 'Mono');
      expect(audioDetail(codec: null, channels: null), isNull);
    });

    test('falls back to the code or a generic name', () {
      expect(
        trackLabels([
          (title: null, language: 'xyz'),
          (title: null, language: null),
          (title: ' ', language: 'und'),
        ], fallback: 'Pista'),
        ['XYZ', 'Pista (1)', 'Pista (2)'],
      );
    });
  });

  group('activeTrackId', () {
    test('keeps an explicit choice', () {
      expect(activeTrackId(current: '3', resolved: '1'), '3');
      expect(activeTrackId(current: 'no', resolved: '1'), 'no');
    });

    test('resolves the automatic choice to the track mpv picked', () {
      expect(activeTrackId(current: 'auto', resolved: '2'), '2');
      expect(activeTrackId(current: 'auto', resolved: 'no'), 'no');
    });

    test('has no active track when auto cannot be resolved', () {
      expect(activeTrackId(current: 'auto', resolved: null), isNull);
    });
  });

  group('showTrackPicker', () {
    testWidgets('on a phone is a side panel that uses its full width', (
      tester,
    ) async {
      // A landscape phone with a camera cutout on the left.
      tester.view
        ..physicalSize = const Size(960, 400)
        ..devicePixelRatio = 1
        ..padding = const FakeViewPadding(left: 52)
        ..viewPadding = const FakeViewPadding(left: 52);
      addTearDown(tester.view.reset);

      await _open(tester, [
        TrackPickerOption(
          label: 'One',
          selected: true,
          onSelected: () async {},
        ),
      ]);

      final panel = tester.getRect(find.byKey(const Key('side-panel')));
      expect(panel.right, 960);
      expect(panel.height, 400);
      expect(panel.width, lessThanOrEqualTo(480));
      // The tile keeps the sheet padding instead of being pushed in by the
      // cutout inset.
      final row = tester.getRect(find.widgetWithText(SelectorTile, 'One'));
      expect(row.left, greaterThan(panel.left));
      expect(row.right, lessThan(panel.right));
    });

    testWidgets('the panel title is not glued to the top edge', (tester) async {
      tester.view
        ..physicalSize = const Size(960, 400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await _open(tester, [
        TrackPickerOption(
          label: 'One',
          selected: false,
          onSelected: () async {},
        ),
      ]);

      final panel = tester.getRect(find.byKey(const Key('side-panel')));
      final title = tester.getRect(find.text('Audio'));
      expect(title.top - panel.top, greaterThanOrEqualTo(16));
    });

    testWidgets('on Windows stays a centred dialog', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      await _open(tester, [
        TrackPickerOption(
          label: 'One',
          selected: false,
          onSelected: () async {},
        ),
      ]);

      expect(find.byKey(const Key('side-panel')), findsNothing);
      expect(find.byType(Dialog), findsOneWidget);
    });

    testWidgets('options are selector tiles under the title', (tester) async {
      await _open(tester, [
        TrackPickerOption(
          label: 'One',
          selected: false,
          onSelected: () async {},
        ),
      ]);

      expect(find.byType(SelectorTile), findsOneWidget);
      expect(find.byType(SelectorSheetHeader), findsOneWidget);
    });

    testWidgets('marks the selected option with the accent colour', (
      tester,
    ) async {
      await _open(tester, [
        TrackPickerOption(
          label: 'One',
          selected: false,
          onSelected: () async {},
        ),
        TrackPickerOption(
          label: 'Two',
          selected: true,
          onSelected: () async {},
        ),
      ]);

      expect(find.text('Audio'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      final selected = tester.widget<SelectorTile>(
        find.widgetWithText(SelectorTile, 'Two'),
      );
      expect(selected.selected, isTrue);
      expect(
        tester
            .widget<SelectorTile>(find.widgetWithText(SelectorTile, 'One'))
            .selected,
        isFalse,
      );
    });

    testWidgets('runs the selection and closes the sheet', (tester) async {
      var chosen = '';
      await _open(tester, [
        TrackPickerOption(
          label: 'One',
          selected: false,
          onSelected: () async => chosen = 'one',
        ),
      ]);

      await tester.tap(find.text('One'));
      await tester.pumpAndSettle();

      expect(chosen, 'one');
      expect(find.text('Audio'), findsNothing);
    });

    testWidgets('shows the empty message only without options', (tester) async {
      await _open(tester, const [], emptyMessage: 'Nothing here');

      expect(find.text('Nothing here'), findsOneWidget);
    });
  });
}
