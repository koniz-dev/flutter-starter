import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Helper class for memory management and leak detection
///
/// This class provides utilities for managing memory, detecting potential
/// leaks, and optimizing memory usage.
class MemoryHelper {
  MemoryHelper._();

  /// Clears image cache to free memory
  static void clearImageCache() {
    imageCache
      ..clear()
      ..clearLiveImages();
  }

  /// Emits a debug-only memory diagnostic; retained for API compatibility.
  ///
  /// This method does not request garbage collection. The runtime manages
  /// collection; owners must dispose their resources when they are finished.
  static void forceGC() {
    if (kDebugMode) {
      debugPrint('Memory diagnostic: garbage collection is runtime-managed');
    }
  }

  /// Gets memory usage information
  ///
  /// Returns a map with memory statistics
  static Map<String, dynamic> getMemoryInfo() {
    return {
      'imageCacheSize': imageCache.currentSize,
      'imageCacheSizeBytes': imageCache.currentSizeBytes,
      'imageCacheMaxSize': imageCache.maximumSize,
      'imageCacheMaxSizeBytes': imageCache.maximumSizeBytes,
    };
  }

  /// Optimizes image cache settings
  ///
  /// [maxSize] - Maximum number of images to cache
  /// [maxSizeBytes] - Maximum cache size in bytes
  static void optimizeImageCache({int? maxSize, int? maxSizeBytes}) {
    if (maxSize != null) {
      imageCache.maximumSize = maxSize;
    }
    if (maxSizeBytes != null) {
      imageCache.maximumSizeBytes = maxSizeBytes;
    }
  }

  /// Clears the image cache and emits the debug-only memory diagnostic.
  ///
  /// Resource owners remain responsible for their own disposal.
  static Future<void> disposeResources() async {
    clearImageCache();
    forceGC();
  }
}

/// Typedef for disposable resources
typedef Disposable = void Function();

/// Mixin for automatic disposal tracking
///
/// Use this mixin in StatefulWidget states to track disposal
mixin DisposalTracker<T extends StatefulWidget> on State<T> {
  final List<Disposable> _disposables = [];

  /// Registers a disposable resource
  void registerDisposable(Disposable disposable) {
    _disposables.add(disposable);
  }

  /// Calls every registered disposable, then `super.dispose()`, even when
  /// one of them throws: stopping at the first failure leaked the rest and
  /// skipped the state's own teardown. Each failure is reported through
  /// [FlutterError.reportError].
  @override
  void dispose() {
    for (final disposable in _disposables) {
      try {
        disposable();
      } on Object catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'memory_helper',
            context: ErrorDescription('while running a registered disposable'),
          ),
        );
      }
    }
    _disposables.clear();
    super.dispose();
  }
}
