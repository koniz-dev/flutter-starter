import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_starter/core/utils/image_cache_helper.dart';
import 'package:material_ui/material_ui.dart';

/// Optimized image widget with automatic caching and error handling
///
/// This widget provides:
/// - Automatic image caching
/// - Placeholder while loading
/// - Error handling with fallback
/// - Memory-efficient loading, decoded at the device's real pixel density
/// - Optional preloading, fired once per URL rather than on every rebuild
///
/// Example:
/// ```dart
/// OptimizedImage(
///   imageUrl: 'https://example.com/image.jpg',
///   semanticLabel: 'Profile photo',
///   placeholder: CircularProgressIndicator(),
///   errorWidget: Icon(Icons.error),
/// )
/// ```
class OptimizedImage extends StatefulWidget {
  /// Creates an [OptimizedImage] widget
  const OptimizedImage({
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
    this.semanticLabel,
    this.preload = false,
    super.key,
  });

  /// URL of the image to load
  final String imageUrl;

  /// Optional width constraint, in logical pixels
  final double? width;

  /// Optional height constraint, in logical pixels
  final double? height;

  /// How the image should be inscribed into the available space
  final BoxFit fit;

  /// Widget to show while image is loading
  final Widget? placeholder;

  /// Widget to show if image fails to load
  final Widget? errorWidget;

  /// Alt text announced by screen readers
  ///
  /// When null the image is treated as decorative and excluded from the
  /// semantics tree, rather than surfacing as an unlabeled node.
  final String? semanticLabel;

  /// Whether to preload the image before displaying
  ///
  /// The preload fires once per [imageUrl], not on every rebuild.
  final bool preload;

  /// Test seam for observing preloads without touching the network.
  ///
  /// When non-null it replaces [ImageCacheHelper.preloadImage]. `image` is
  /// the provider the widget displays, so the preload warms that cache entry.
  /// Tests must reset it, and nothing in `lib/` may set it.
  @visibleForTesting
  static Future<bool> Function(
    String url, {
    BuildContext? context,
    ImageProvider<Object>? image,
  })?
  debugPreloader;

  @override
  State<OptimizedImage> createState() => _OptimizedImageState();
}

class _OptimizedImageState extends State<OptimizedImage> {
  String? _preloadedUrl;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybePreload();
  }

  @override
  void didUpdateWidget(OptimizedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _preloadedUrl = null;
    }
    _maybePreload();
  }

  void _maybePreload() {
    if (!widget.preload ||
        widget.imageUrl.isEmpty ||
        _preloadedUrl == widget.imageUrl) {
      return;
    }
    // Recorded before awaiting so a rebuild during the load does not re-fire
    // it - the old `StatelessWidget` retried a failing URL on every rebuild.
    _preloadedUrl = widget.imageUrl;
    // The provider build() displays, not a plain NetworkImage: a sized image
    // shows a ResizeImage, whose cache key differs, so preloading the
    // full-size image fetched it twice and cached it twice.
    final image = _imageProvider(context);
    final preloader = OptimizedImage.debugPreloader;
    if (preloader != null) {
      unawaited(preloader(widget.imageUrl, context: context, image: image));
    } else {
      unawaited(
        ImageCacheHelper.preloadImage(
          widget.imageUrl,
          context: context,
          image: image,
        ),
      );
    }
  }

  /// The provider this widget displays: the network image, resized for the
  /// box when it has a size.
  ImageProvider<Object> _imageProvider(BuildContext context) {
    // `cacheWidth`/`cacheHeight` are in PHYSICAL pixels while `width`/`height`
    // are logical, so decoding at the logical size alone produced a bitmap
    // `devicePixelRatio` times too small - visibly blurry on any modern phone.
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);

    final cacheWidth = _physicalPixels(widget.width, devicePixelRatio);
    final cacheHeight = _physicalPixels(widget.height, devicePixelRatio);
    final networkImage = NetworkImage(widget.imageUrl);
    if (cacheWidth == null && cacheHeight == null) return networkImage;
    return _AspectPreservingResizeImage(
      networkImage,
      width: cacheWidth,
      height: cacheHeight,
      fillsBox: _fillsBox(widget.fit),
    );
  }

  /// Whether [fit] can paint the image larger than its fit-inside size.
  ///
  /// `cover` (and `fill`, `fitWidth`, `fitHeight`) scales the image until the
  /// box is covered on both axes, so a decode that only fits inside the box
  /// was upscaled on its short axis.
  static bool _fillsBox(BoxFit fit) => switch (fit) {
    BoxFit.cover || BoxFit.fill || BoxFit.fitWidth || BoxFit.fitHeight => true,
    BoxFit.contain || BoxFit.scaleDown || BoxFit.none => false,
  };

  @override
  Widget build(BuildContext context) {
    return Image(
      image: _imageProvider(context),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      semanticLabel: widget.semanticLabel,
      excludeFromSemantics: widget.semanticLabel == null,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }
        return widget.placeholder ??
            Center(
              child: CircularProgressIndicator(
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                    : null,
              ),
            );
      },
      errorBuilder: (context, error, stackTrace) {
        return widget.errorWidget ??
            Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
            );
      },
    );
  }

  static int? _physicalPixels(double? logical, double devicePixelRatio) {
    if (logical == null || !logical.isFinite || logical <= 0) {
      return null;
    }
    return (logical * devicePixelRatio).round();
  }
}

// ResizeImage keeps the provider/cache/loading machinery. Its fit decoder can
// round an extreme aspect ratio down to a zero-sized axis, so supply a bounded
// target size directly from the intrinsic dimensions and keep each axis >= 1.
//
// With [fillsBox] the decode covers the box (the larger of the two scales)
// instead of fitting inside it (the smaller). The two need different cache
// entries, and ResizeImageKey holds only width, height and policy, so the
// policy carries the difference: `exact` keys a covering decode, `fit` a
// fitting one. The policy does nothing else here - loadImage below replaces
// the target size ResizeImage would compute from it.
class _AspectPreservingResizeImage extends ResizeImage {
  const _AspectPreservingResizeImage(
    super.imageProvider, {
    required this.fillsBox,
    super.width,
    super.height,
  }) : super(
         policy: fillsBox ? ResizeImagePolicy.exact : ResizeImagePolicy.fit,
       );

  final bool fillsBox;

  @override
  ImageStreamCompleter loadImage(
    ResizeImageKey key,
    ImageDecoderCallback decode,
  ) {
    return super.loadImage(key, (buffer, {getTargetSize}) {
      return decode(
        buffer,
        getTargetSize: (intrinsicWidth, intrinsicHeight) {
          final scales = [
            if (width != null) width! / intrinsicWidth,
            if (height != null) height! / intrinsicHeight,
          ];
          // Never decode above the intrinsic size: that costs memory and
          // adds no detail.
          final scale = math.min(
            1,
            fillsBox ? scales.reduce(math.max) : scales.reduce(math.min),
          );
          return ui.TargetImageSize(
            width: math.max(1, (intrinsicWidth * scale).floor()),
            height: math.max(1, (intrinsicHeight * scale).floor()),
          );
        },
      );
    });
  }
}

/// Optimized image with automatic aspect ratio preservation
class OptimizedAspectImage extends StatelessWidget {
  /// Creates an [OptimizedAspectImage] widget
  const OptimizedAspectImage({
    required this.imageUrl,
    required this.aspectRatio,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
    this.semanticLabel,
    super.key,
  });

  /// URL of the image to load
  final String imageUrl;

  /// Aspect ratio to maintain
  final double aspectRatio;

  /// How the image should be inscribed into the available space
  final BoxFit fit;

  /// Widget to show while image is loading
  final Widget? placeholder;

  /// Widget to show if image fails to load
  final Widget? errorWidget;

  /// Alt text announced by screen readers
  ///
  /// When null the image is treated as decorative.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: OptimizedImage(
        imageUrl: imageUrl,
        fit: fit,
        placeholder: placeholder,
        errorWidget: errorWidget,
        semanticLabel: semanticLabel,
      ),
    );
  }
}
