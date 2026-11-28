import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_starter/core/utils/image_cache_helper.dart';
import 'package:flutter_starter/shared/widgets/optimized_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// 1x1 transparent PNG.
final Uint8List _kTestPng = Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

Uint8List _responsePng = _kTestPng;

/// Every URL fetched through [_TestHttpClient], in order.
final List<Uri> _requests = <Uri>[];

class _TestHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _TestHttpClient();
  }
}

class _TestHttpClient implements HttpClient {
  @override
  bool autoUncompress = false;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    _requests.add(url);
    return _TestHttpClientRequest(url);
  }

  // Image.network uses getUrl; other members are unused in these tests.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestHttpClientRequest implements HttpClientRequest {
  _TestHttpClientRequest(this._url);

  final Uri _url;

  @override
  Future<HttpClientResponse> close() async {
    final shouldFail = _url.host.contains('invalid-url-that-will-fail.com');
    return _TestHttpClientResponse(
      statusCode: shouldFail ? HttpStatus.notFound : HttpStatus.ok,
      body: shouldFail ? Uint8List(0) : _responsePng,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _TestHttpClientResponse({required this.statusCode, required Uint8List body})
    : _body = body;

  final Uint8List _body;

  @override
  final int statusCode;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  int get contentLength => _body.length;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_body).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    HttpOverrides.global = _TestHttpOverrides();
  });

  tearDownAll(() {
    HttpOverrides.global = null;
  });

  // Every preload goes through the seam, never ImageCacheHelper.preloadImage:
  // the real path starts a 10 s precache timeout that is still pending when a
  // test ends, unless an earlier test already left the URL in the shared
  // imageCache - so the result depended on test order.
  // ImageCacheHelper's own tests cover the
  // real path.
  late List<String> preloaded;
  setUp(() {
    _responsePng = _kTestPng;
    preloaded = <String>[];
    OptimizedImage.debugPreloader = (url, {context, image}) async {
      preloaded.add(url);
      return true;
    };
  });
  tearDown(() => OptimizedImage.debugPreloader = null);

  // `contain` decodes to fit inside the box. `cover`, the default, paints
  // the image over the whole box, so it decodes to cover it: fitting inside
  // left the short axis upscaled 2x on a 2:1 image in a square box. Neither
  // decodes above the source size.
  for (final (
        sourceWidth,
        sourceHeight,
        boundWidth,
        boundHeight,
        fit,
        targetWidth,
        targetHeight,
      )
      in [
        (400, 200, 100, 100, BoxFit.contain, 100, 50),
        (400, 200, 100, null, BoxFit.contain, 100, 50),
        (400, 200, null, 100, BoxFit.contain, 200, 100),
        (400, 1, 100, 100, BoxFit.contain, 100, 1),
        (400, 1, 100, null, BoxFit.contain, 100, 1),
        (400, 1, null, 100, BoxFit.contain, 400, 1),
        (1, 400, 100, 100, BoxFit.contain, 1, 100),
        (1, 400, 100, null, BoxFit.contain, 1, 400),
        (1, 400, null, 100, BoxFit.contain, 1, 100),
        (400, 200, 100, 100, BoxFit.cover, 200, 100),
        (200, 400, 100, 100, BoxFit.cover, 100, 200),
        (400, 200, 100, null, BoxFit.cover, 100, 50),
        (400, 200, null, 100, BoxFit.cover, 200, 100),
        (400, 1, 100, 100, BoxFit.cover, 400, 1),
        (1, 400, 100, 100, BoxFit.cover, 1, 400),
        (400, 200, 800, 800, BoxFit.cover, 400, 200),
      ]) {
    testWidgets('${sourceWidth}x$sourceHeight decode into '
        '${boundWidth}x$boundHeight with ${fit.name} respects bounds', (
      tester,
    ) async {
      _responsePng = (await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawRect(
          ui.Rect.fromLTWH(
            0,
            0,
            sourceWidth.toDouble(),
            sourceHeight.toDouble(),
          ),
          ui.Paint()..color = Colors.blue,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(sourceWidth, sourceHeight);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        picture.dispose();
        return bytes!.buffer.asUint8List();
      }))!;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl:
                  'https://example.com/${sourceWidth}x$sourceHeight-${boundWidth}x$boundHeight-${fit.name}.png',
              width: boundWidth?.toDouble(),
              height: boundHeight?.toDouble(),
              fit: fit,
            ),
          ),
        ),
      );
      final provider = tester.widget<Image>(find.byType(Image)).image;
      final decoded = await tester.runAsync(() async {
        final result = Completer<ImageInfo>();
        final stream = provider.resolve(ImageConfiguration.empty);
        final listener = ImageStreamListener(
          (image, synchronousCall) => result.complete(image.clone()),
          onError: result.completeError,
        );
        stream.addListener(listener);
        try {
          return await result.future.timeout(const Duration(seconds: 5));
        } finally {
          stream.removeListener(listener);
        }
      });
      expect(decoded, isNotNull);
      addTearDown(decoded!.dispose);
      expect(decoded.image.width, targetWidth);
      expect(decoded.image.height, targetHeight);
    });
  }

  testWidgets('a sized preload warms the entry the widget displays: one '
      'request, one cache entry, at the resized size', (tester) async {
    // The real ImageCacheHelper path, through the seam only to prove the
    // preload ran: otherwise one request would also be what no preload at
    // all looks like.
    var preloads = 0;
    OptimizedImage.debugPreloader = (url, {context, image}) {
      preloads++;
      return ImageCacheHelper.preloadImage(url, context: context, image: image);
    };
    const url = 'https://example.com/preload-400x200.png';
    _responsePng = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 400, 200),
        ui.Paint()..color = Colors.blue,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(400, 200);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      return bytes!.buffer.asUint8List();
    }))!;
    imageCache
      ..clear()
      ..clearLiveImages();
    _requests.clear();
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: OptimizedImage(
            imageUrl: url,
            width: 100,
            height: 100,
            preload: true,
          ),
        ),
      ),
    );
    final provider = tester.widget<Image>(find.byType(Image)).image;
    final decoded = await tester.runAsync(() async {
      final result = Completer<ImageInfo>();
      final stream = provider.resolve(ImageConfiguration.empty);
      final listener = ImageStreamListener(
        (image, synchronousCall) => result.complete(image.clone()),
        onError: result.completeError,
      );
      stream.addListener(listener);
      try {
        return await result.future.timeout(const Duration(seconds: 5));
      } finally {
        stream.removeListener(listener);
      }
    });
    await tester.pump();
    addTearDown(decoded!.dispose);

    expect(
      _requests.where((uri) => uri.toString() == url),
      hasLength(1),
      reason: 'the preload and the widget share one fetch',
    );
    expect(preloads, 1);
    expect(
      imageCache.containsKey(
        await provider.obtainKey(ImageConfiguration.empty),
      ),
      isTrue,
    );
    expect(
      imageCache.containsKey(const NetworkImage(url)),
      isFalse,
      reason: 'no full-size entry beside the resized one',
    );
    expect(imageCache.currentSize, 1);
    expect(decoded.image.width, 200, reason: 'cover over a 100x100 box');
    expect(decoded.image.height, 100);
  });

  group('OptimizedImage', () {
    testWidgets('should display image with URL', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(imageUrl: 'https://example.com/image.jpg'),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('should show placeholder while loading', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://example.com/image.jpg',
              placeholder: CircularProgressIndicator(),
            ),
          ),
        ),
      );

      // Image might load instantly in test, but placeholder widget is set
      expect(find.byType(OptimizedImage), findsOneWidget);
    });

    testWidgets('should show error widget on load failure', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://invalid-url-that-will-fail.com/image.jpg',
              errorWidget: Icon(Icons.error),
            ),
          ),
        ),
      );

      // Wait for image load attempt
      await tester.pumpAndSettle();

      // Error widget should be shown if image fails to load
      expect(find.byIcon(Icons.error), findsOneWidget);
    });

    testWidgets('should support width and height constraints', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://example.com/image.jpg',
              width: 100,
              height: 100,
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('should support custom fit', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://example.com/image.jpg',
              fit: BoxFit.contain,
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('should preload image when preload is true', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://example.com/image.jpg',
              preload: true,
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
      await tester.pump();
      expect(preloaded, ['https://example.com/image.jpg']);
    });

    testWidgets('should not preload when imageUrl is empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: OptimizedImage(imageUrl: '', preload: true)),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
      await tester.pump();
      expect(preloaded, isEmpty);
    });

    testWidgets('should not preload when preload is false', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(imageUrl: 'https://example.com/image.jpg'),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
      await tester.pump();
      expect(preloaded, isEmpty);
    });

    testWidgets('should forward a semantic label', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://example.com/image.jpg',
              semanticLabel: 'Profile photo',
            ),
          ),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      expect(image.semanticLabel, 'Profile photo');
      expect(image.excludeFromSemantics, isFalse);
    });

    testWidgets('should handle null width and height for cache', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(imageUrl: 'https://example.com/image.jpg'),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('should convert width and height to int for cache', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://example.com/image.jpg',
              width: 100.5,
              height: 200.7,
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });
  });

  group('OptimizedAspectImage', () {
    testWidgets('should maintain aspect ratio', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedAspectImage(
              imageUrl: 'https://example.com/image.jpg',
              aspectRatio: 16 / 9,
            ),
          ),
        ),
      );

      expect(find.byType(AspectRatio), findsOneWidget);
      expect(find.byType(OptimizedImage), findsOneWidget);
    });

    testWidgets('should support custom fit', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedAspectImage(
              imageUrl: 'https://example.com/image.jpg',
              aspectRatio: 1,
            ),
          ),
        ),
      );

      expect(find.byType(AspectRatio), findsOneWidget);
    });

    testWidgets('should support placeholder and error widget', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedAspectImage(
              imageUrl: 'https://example.com/image.jpg',
              aspectRatio: 1,
              placeholder: CircularProgressIndicator(),
              errorWidget: Icon(Icons.error),
            ),
          ),
        ),
      );

      expect(find.byType(AspectRatio), findsOneWidget);
    });

    testWidgets('should forward a semantic label', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedAspectImage(
              imageUrl: 'https://example.com/image.jpg',
              aspectRatio: 1,
              semanticLabel: 'Cover art',
            ),
          ),
        ),
      );

      expect(find.byType(AspectRatio), findsOneWidget);
      expect(
        tester.widget<Image>(find.byType(Image)).semanticLabel,
        'Cover art',
      );
    });
  });

  group('OptimizedImage - Error Builder Coverage', () {
    testWidgets('should use default error widget when errorWidget is null', (
      tester,
    ) async {
      // This test covers the errorBuilder path when errorWidget is null
      // (lines 89-93: return errorWidget ?? Icon(...))
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://invalid-url-that-will-fail.com/image.jpg',
              // errorWidget is null, so default Icon should be used
            ),
          ),
        ),
      );

      // Wait for image load attempt
      await tester.pumpAndSettle();

      // Should show default error icon
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('should handle preload when imageUrl is not empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(
              imageUrl: 'https://example.com/image.jpg',
              preload: true,
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
      expect(preloaded, ['https://example.com/image.jpg']);
    });

    testWidgets('should not preload when preload is false', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OptimizedImage(imageUrl: 'https://example.com/image.jpg'),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
      await tester.pump();
      expect(preloaded, isEmpty);
    });
  });
}
