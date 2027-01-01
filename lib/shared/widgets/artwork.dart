import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/user_agent_client.dart';
import 'package:streamora/shared/widgets/artwork_cache.dart';

/// Artwork that shows [imageUrl] when available and otherwise a gradient
/// generated from [title], so catalogs without images still look designed.
class Artwork extends StatelessWidget {
  /// Creates artwork.
  const new({
    required this.title,
    this.imageUrl,
    this.showTitle = true,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.missing,
    super.key,
  });

  /// Used to derive the generated gradient and the printed title.
  final String title;

  /// Remote image, or a `file:` address of one saved on the device (what
  /// downloads keep so they look right without a connection).
  final String? imageUrl;

  /// Whether the generated fallback prints the title.
  final bool showTitle;

  /// How a remote image fills the box.
  final BoxFit fit;

  /// Which part of the image stays in view when [fit] crops it.
  final Alignment alignment;

  /// Shown when there is no image or it fails, instead of the generated
  /// one. A neutral block covers the loading.
  final Widget? missing;

  @override
  Widget build(BuildContext context) {
    final fallback = _Generated(title: title, showTitle: showTitle);
    final missing = this.missing ?? fallback;
    final url = imageUrl;
    if (url == null || url.isEmpty) return missing;
    if (url.startsWith('file:')) {
      return Image.file(
        File.fromUri(Uri.parse(url)),
        fit: fit,
        alignment: alignment,
        errorBuilder: (_, _, _) => missing,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounded =
            constraints.hasBoundedWidth && constraints.hasBoundedHeight;
        final scale = MediaQuery.devicePixelRatioOf(context);
        // Bound the box's longer side only. Given both sides, the decoder
        // squeezes the image to the shape of the box: a poster standing in
        // for a wide backdrop came out stretched and blurry, and there was
        // nothing left for [alignment] to crop.
        final wide = bounded && constraints.maxWidth >= constraints.maxHeight;
        final width = bounded && wide
            ? (constraints.maxWidth * scale).round().clamp(1, 2048)
            : null;
        final height = bounded && !wide
            ? (constraints.maxHeight * scale).round().clamp(1, 2048)
            : null;
        // Decode at display size, but leave the downloaded file untouched:
        // disk resizing re-encodes artwork and broke images on Xtream origins.
        return CachedNetworkImage(
          imageUrl: url,
          cacheManager: artworkCacheManager,
          httpHeaders: const {'User-Agent': xtreamUserAgent},
          memCacheWidth: width,
          memCacheHeight: height,
          fit: fit,
          alignment: alignment,
          // Swap the placeholder out fast: the package default keeps its title
          // over the poster for a second, and fading layers cost paint while
          // scrolling.
          fadeInDuration: Durations.short4,
          fadeOutDuration: Durations.short3,
          placeholder: (_, _) =>
              _Generated(title: title, showTitle: showTitle, loading: true),
          errorWidget: (_, _, _) => missing,
        );
      },
    );
  }
}

class _Generated extends StatelessWidget {
  const new({
    required this.title,
    required this.showTitle,
    this.loading = false,
  });

  final String title;
  final bool showTitle;

  /// Neutral while the image downloads, so colour means there is none.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    // Placeholder titles would paint every loading card the same colour.
    if (Skeletonizer.maybeOf(context)?.enabled ?? false) {
      return const ColoredBox(
        color: AppColors.surface,
        child: SizedBox.expand(),
      );
    }
    final label = showTitle
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: loading ? AppColors.textMuted : AppColors.text,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
            ),
          )
        : const SizedBox.expand();
    if (loading) return ColoredBox(color: AppColors.surface, child: label);
    final hash = title.codeUnits.fold<int>(
      7,
      (h, c) => (h * 31 + c) & 0xFFFFFF,
    );
    final (top, bottom) = AppColors.artwork[hash % AppColors.artwork.length];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, bottom],
        ),
      ),
      child: label,
    );
  }
}
