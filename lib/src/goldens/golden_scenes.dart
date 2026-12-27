import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test_goldens/flutter_test_goldens.dart';
import 'package:flutter_test_goldens/src/png/open_golden_metadata.dart';
import 'package:image/image.dart';
import 'package:open_golden/open_golden.dart';

/// Reads a golden scene PNG [file], returning its parsed [GoldenSceneMetadata],
/// underlying [OpenGoldenDocument], and extracted [ScreenshotCollection].
({
  GoldenSceneMetadata metadata,
  OpenGoldenDocument document,
  ScreenshotCollection screenshots,
}) readGoldenSceneFromFile(File file) {
  FtgLog.pipeline.fine("Extracting golden collection from golden image.");

  // Read the scene PNG data into memory.
  final scenePngBytes = file.readAsBytesSync();

  // Extract scene metadata from PNG via OpenGolden (with legacy fallback).
  late final OpenGoldenDocument? document;
  try {
    document = readOpenGoldenOrLegacyScene(scenePngBytes);
  } catch (exception, stackTrace) {
    throw Error.throwWithStackTrace(
      Exception('''
Failed to parse scene metadata for file: ${file.uri}.

Originating exception: $exception

The given stack trace belongs to the originating exception.'''),
      stackTrace,
    );
  }

  if (document == null) {
    throw Exception("Golden image is missing scene metadata: ${file.path}");
  }

  if (document.sceneType != SceneType.golden) {
    throw Exception(
      "Expected a golden scene in ${file.path}, but found sceneType '${document.sceneType.value}'.",
    );
  }

  final canvasSize = readPngCanvasSize(scenePngBytes);
  late final GoldenSceneMetadata sceneMetadata;
  try {
    sceneMetadata = GoldenSceneMetadata.fromOpenGoldenDocument(
      document,
      canvasSize: canvasSize,
    );
  } catch (exception, stackTrace) {
    throw Error.throwWithStackTrace(
      Exception('''
Failed to interpret OpenGolden metadata for file: ${file.uri}.

Originating exception: $exception

The given stack trace belongs to the originating exception.'''),
      stackTrace,
    );
  }

  // Decode PNG data to an image.
  final sceneImage = decodePng(scenePngBytes);
  if (sceneImage == null) {
    // TODO: report error in structured way.
    throw Exception("Failed to decode golden scene as a PNG.");
  }

  // Extract the golden images from the scene image.
  final screenshots = _extractCollectionFromSceneBitmap(sceneMetadata, sceneImage);

  return (
    metadata: sceneMetadata,
    document: document,
    screenshots: screenshots,
  );
}

/// Extracts a [ScreenshotCollection] from a golden scene within the given image [file].
///
/// A golden scene is an image that contains some number of individual golden files within it.
/// In other words, a single image contains (possibly) many different golden images.
///
/// This function loads the scene image from the [file], extracts each individual golden
/// image from the scene, and then returns all of those golden images as a [ScreenshotCollection].
ScreenshotCollection extractGoldenCollectionFromSceneFile(File file) {
  return readGoldenSceneFromFile(file).screenshots;
}

/// Extracts a [ScreenshotCollection] from a golden scene within the current widget tree.
///
/// A golden scene is an image that contains some number of individual golden screenshots within it.
/// In other words, a single image contains (possibly) many different golden images.
///
/// This function screenshots the part of the Flutter UI within the given [sceneBounds], extracts
/// each individual golden image from the scene, and then returns all of those golden images as
/// a [ScreenshotCollection].
///
/// WARNING: When running this method within a test suite, this method must be run with
/// `tester.runAsync()` because this method moves image data from the Flutter engine to
/// the framework, which can only happen with real async support, which is otherwise
/// disabled in tests. If your test hangs, this is probably why.
///
/// ```dart
///   late final GoldenCollection collection;
///   await tester.runAsync(() async {
///     collection = await extractGoldenCollectionFromSceneWidgetTree(tester);
///   });
/// ```
Future<ScreenshotCollection> extractGoldenCollectionFromSceneWidgetTree(
  WidgetTester tester,
  GoldenSceneMetadata sceneMetadata, [
  Finder? sceneBounds,
]) async {
  FtgLog.pipeline.fine("Extracting golden collection from widget tree.");
  final renderRepaintBoundary = _findNearestRepaintBoundary(sceneBounds ?? find.byType(GoldenSceneBounds));
  if (renderRepaintBoundary == null) {
    // TODO: use structured error
    throw Exception(
      "Can't create golden collection from widget tree because we couldn't find a repaint boundary at or above the given bounds finder: $sceneBounds",
    );
  }

  // Screenshot the widget tree.
  final treeFlutterImage = renderRepaintBoundary.toImageSync();
  final treeRawImageData = (await treeFlutterImage.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  final treeImage = decodePng(treeRawImageData)!;

  // Extract the golden images from the scene image.
  return _extractCollectionFromSceneBitmap(sceneMetadata, treeImage);
}

ScreenshotCollection _extractCollectionFromSceneBitmap(GoldenSceneMetadata sceneMetadata, Image sceneImage) {
  // Cut each golden image out of the scene.
  final goldenImages = <String, GoldenSceneScreenshot>{};
  for (final golden in sceneMetadata.images) {
    final image = copyCrop(
      sceneImage,
      x: golden.topLeft.dx.round(),
      y: golden.topLeft.dy.round(),
      width: golden.size.width.round(),
      height: golden.size.height.round(),
    );

    goldenImages[golden.id] = GoldenSceneScreenshot(
      golden.id,
      golden.metadata,
      image,
      image.getBytes(),
    );
  }

  return ScreenshotCollection(goldenImages);
}

RenderRepaintBoundary? _findNearestRepaintBoundary(Finder bounds) {
  var renderObject = bounds.evaluate().single.renderObject!;
  while (renderObject is! RenderRepaintBoundary && renderObject.parent != null) {
    renderObject = renderObject.parent!;
  }

  return renderObject is RenderRepaintBoundary ? renderObject : null;
}

/// Metadata that describes the golden images that appear in a given scene, such as each
/// golden's position and size.
///
/// A golden scene only exists after rendering golden images to a widget tree or a file.
/// This is because golden images don't have any particular offset or size until they're
/// positioned in a scene. To work with a related set of golden images that aren't currently
/// displayed in a widget tree or an image file, use [ScreenshotCollection].
///
/// [GoldenSceneMetadata] is used, for example, to extract golden images from a golden scene
/// file, and create a [ScreenshotCollection] to run golden comparisons.
///
/// [GoldenSceneMetadata] does NOT contain golden pixel data - it only tells you where to
/// find golden pixels within a scene image.
class GoldenSceneMetadata {
  /// Creates [GoldenSceneMetadata] from an OpenGolden [document].
  ///
  /// Throws an [ArgumentError] if [document.sceneType] is not [SceneType.golden].
  /// When a single-image OpenGolden document omits `bounds`, [canvasSize] is
  /// used as the full-canvas bounds.
  static GoldenSceneMetadata fromOpenGoldenDocument(
    OpenGoldenDocument document, {
    PixelSize? canvasSize,
  }) {
    if (document.sceneType != SceneType.golden) {
      throw ArgumentError(
        'Expected OpenGoldenDocument with sceneType "golden", got "${document.sceneType.value}".',
      );
    }

    final entries = document.goldens;
    final List<GoldenImageMetadata> images;
    if (entries != null) {
      images = [
        for (final entry in entries)
          GoldenImageMetadata.fromOpenGoldenImageEntry(
            entry,
            sceneEnvironment: document.environment,
            canvasSize: canvasSize,
          ),
      ];
    } else if (canvasSize != null) {
      final platformName = document.environment?.simulatedPlatform;
      images = [
        GoldenImageMetadata(
          id: document.name ?? '1',
          metadata: GoldenScreenshotMetadata(
            description: document.description ?? document.name ?? '',
            simulatedPlatform:
                platformName != null ? parseOpenGoldenPlatform(platformName) : defaultTargetPlatform,
          ),
          topLeft: ui.Offset.zero,
          size: ui.Size(canvasSize.width.toDouble(), canvasSize.height.toDouble()),
        ),
      ];
    } else {
      images = const [];
    }

    return GoldenSceneMetadata(
      description: document.description ?? document.name ?? '',
      images: images,
    );
  }

  @Deprecated('Use GoldenSceneMetadata.fromOpenGoldenDocument instead.')
  static GoldenSceneMetadata fromJson(Map<String, dynamic> json) {
    return GoldenSceneMetadata(
      description: json["description"] ?? "",
      images: [
        for (final imageJson in (json["images"] as List<dynamic>)) //
          // ignore: deprecated_member_use_from_same_package
          GoldenImageMetadata.fromJson(imageJson),
      ],
    );
  }

  const GoldenSceneMetadata({
    required this.description,
    required this.images,
  });

  final String description;
  final List<GoldenImageMetadata> images;

  /// Converts this scene metadata into an [OpenGoldenDocument] with
  /// [SceneType.golden].
  OpenGoldenDocument toOpenGoldenDocument({
    Generator? generator = openGoldenGenerator,
    Environment? environment,
  }) {
    return OpenGoldenDocument(
      sceneType: SceneType.golden,
      description: description,
      generator: generator,
      environment: environment,
      goldens: [
        for (final image in images) image.toOpenGoldenImageEntry(),
      ],
    );
  }

  @Deprecated('Use GoldenSceneMetadata.toOpenGoldenDocument instead.')
  Map<String, dynamic> toJson() {
    return {
      "description": description,
      // ignore: deprecated_member_use_from_same_package
      "images": images.map((image) => image.toJson()).toList(growable: false),
    };
  }
}

/// Metadata that describes an individual image in a golden scene.
///
/// [GoldenImageMetadata] does NOT contain golden pixel data - it only tells you where to
/// find golden pixels within a scene image.
class GoldenImageMetadata {
  /// Creates [GoldenImageMetadata] from an OpenGolden [ImageEntry].
  ///
  /// When [entry.bounds] is `null`, [canvasSize] is used as the full-canvas
  /// bounds (per OpenGolden single-image rules).
  static GoldenImageMetadata fromOpenGoldenImageEntry(
    ImageEntry entry, {
    Environment? sceneEnvironment,
    PixelSize? canvasSize,
  }) {
    final id = entry.id;
    if (id == null || id.isEmpty) {
      throw ArgumentError('OpenGolden ImageEntry is missing a required id.');
    }

    final bounds = entry.bounds;
    final ui.Offset topLeft;
    final ui.Size size;
    if (bounds != null) {
      topLeft = ui.Offset(bounds.x.toDouble(), bounds.y.toDouble());
      size = ui.Size(bounds.width.toDouble(), bounds.height.toDouble());
    } else if (canvasSize != null) {
      topLeft = ui.Offset.zero;
      size = ui.Size(canvasSize.width.toDouble(), canvasSize.height.toDouble());
    } else {
      throw ArgumentError(
        'OpenGolden ImageEntry "$id" is missing bounds and no canvasSize was provided.',
      );
    }

    final effectiveEnvironment =
        sceneEnvironment != null ? sceneEnvironment.merge(entry.environment) : entry.environment;
    final platformName = effectiveEnvironment?.simulatedPlatform;

    return GoldenImageMetadata(
      id: id,
      metadata: GoldenScreenshotMetadata(
        description: entry.description ?? entry.name ?? '',
        simulatedPlatform: platformName != null ? parseOpenGoldenPlatform(platformName) : defaultTargetPlatform,
      ),
      topLeft: topLeft,
      size: size,
    );
  }

  @Deprecated('Use GoldenImageMetadata.fromOpenGoldenImageEntry instead.')
  static GoldenImageMetadata fromJson(Map<String, dynamic> json) {
    return GoldenImageMetadata(
      id: json["id"],
      metadata: GoldenScreenshotMetadata(
        description: json["metadata"]["description"],
        simulatedPlatform: parseOpenGoldenPlatform(json["metadata"]["simulatedPlatform"]),
      ),
      topLeft: ui.Offset(
        (json["topLeft"]["x"] as num).toDouble(),
        (json["topLeft"]["y"] as num).toDouble(),
      ),
      size: ui.Size(
        (json["size"]["width"] as num).toDouble(),
        (json["size"]["height"] as num).toDouble(),
      ),
    );
  }

  const GoldenImageMetadata({
    required this.id,
    required this.metadata,
    required this.topLeft,
    required this.size,
  });

  final String id;
  final GoldenScreenshotMetadata metadata;
  final ui.Offset topLeft;
  final ui.Size size;

  /// Converts this image metadata into an OpenGolden [ImageEntry].
  ImageEntry toOpenGoldenImageEntry() {
    return ImageEntry(
      id: id,
      description: metadata.description,
      bounds: PixelRect(
        x: topLeft.dx.round(),
        y: topLeft.dy.round(),
        width: size.width.round(),
        height: size.height.round(),
      ),
      environment: Environment(
        simulatedPlatform: targetPlatformToOpenGolden(metadata.simulatedPlatform),
      ),
    );
  }

  @Deprecated('Use GoldenImageMetadata.toOpenGoldenImageEntry instead.')
  Map<String, dynamic> toJson() {
    return {
      "id": id,
      "metadata": {
        "description": metadata.description,
        "simulatedPlatform": metadata.simulatedPlatform.name,
      },
      "topLeft": {
        "x": topLeft.dx,
        "y": topLeft.dy,
      },
      "size": {
        "width": size.width,
        "height": size.height,
      },
    };
  }
}

/// Converts a Flutter [TargetPlatform] to its canonical lowercase OpenGolden
/// `simulatedPlatform` string (e.g., `"ios"`, `"android"`, `"macos"`).
String targetPlatformToOpenGolden(TargetPlatform platform) => platform.name.toLowerCase();

/// Parses an OpenGolden (or legacy Flutter) `simulatedPlatform` name into a
/// [TargetPlatform], matching case-insensitively.
TargetPlatform parseOpenGoldenPlatform(String name) {
  final normalized = name.toLowerCase();
  for (final platform in TargetPlatform.values) {
    if (platform.name.toLowerCase() == normalized) {
      return platform;
    }
  }

  throw Exception("Unknown TargetPlatform: $name");
}
