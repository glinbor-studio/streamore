import 'package:material_ui/material_ui.dart';
import 'package:streamora/shared/theme/app_theme.dart';

/// Brief pill shown while the player tries another copy of the
/// channel: «Probando otra fuente · HD».
///
/// Same look as the app selectors (accent tint, accent border) in
/// pill form, floating over the controls without blocking them; the
/// player hides it after a few seconds and never shows it in PiP.
class SourceFailoverNotice extends StatelessWidget {
  /// Creates the notice, naming the [qualityLabel] being tried when
  /// the copy has one.
  const new({this.qualityLabel, super.key});

  /// Quality of the copy being tried, like «HD».
  final String? qualityLabel;

  @override
  Widget build(BuildContext context) {
    final quality = qualityLabel;
    return Material(
      key: const Key('source-failover-notice'),
      color: AppColors.accent.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: const BorderSide(color: AppColors.accent, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.swap_horiz, size: 18, color: AppColors.accent),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                quality == null || quality.isEmpty
                    ? 'Probando otra fuente'
                    : 'Probando otra fuente · $quality',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
