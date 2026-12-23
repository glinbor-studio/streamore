import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/player/presentation/source_failover_notice.dart';
import 'package:streamora/shared/theme/app_theme.dart';

void main() {
  testWidgets('shows the trying-another-source pill in selector blue', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: Center(child: SourceFailoverNotice(qualityLabel: 'HD')),
        ),
      ),
    );

    expect(find.text('Probando otra fuente · HD'), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz), findsOneWidget);
    final material = tester.widget<Material>(
      find.byKey(const Key('source-failover-notice')),
    );
    expect(material.color, AppColors.accent.withValues(alpha: 0.18));
    final shape = material.shape! as RoundedRectangleBorder;
    expect(shape.side.color, AppColors.accent);
    expect(shape.side.width, 1.5);
    expect(shape.borderRadius, BorderRadius.circular(999));
  });

  testWidgets('without a quality label it still reads cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SourceFailoverNotice())),
    );

    expect(find.text('Probando otra fuente'), findsOneWidget);
  });
}
