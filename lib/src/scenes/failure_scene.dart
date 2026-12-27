import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' as material;
import 'package:flutter/widgets.dart' hide Image;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test_goldens/src/goldens/pixel_comparisons.dart';
import 'package:flutter_test_goldens/src/png/open_golden_metadata.dart';
import 'package:image/image.dart';
import 'package:open_golden/open_golden.dart';

import 'package:flutter_test_goldens/flutter_test_goldens.dart';

/// Gap in physical pixels between the 2x2 quadrants in a Gallery failure composite.
const _galleryFailureQuadrantGap = 4;

/// Given a [mismatch] between a golden and a screenshot, generates an image
/// that shows the golden, the screenshot, and the differences between them.
Future<Image> paintGoldenMismatchImages(GoldenMismatch mismatch) async {
  final goldenWidth = mismatch.golden!.image.width;
  final goldenHeight = mismatch.golden!.image.height;

  final screenshotWidth = mismatch.screenshot!.image.width;
  final screenshotHeight = mismatch.screenshot!.image.height;

  final maxWidth = max(goldenWidth, screenshotWidth);
  final maxHeight = max(goldenHeight, screenshotHeight);

  final failureImage = Image(
    width: maxWidth * 2,
    height: maxHeight * 2,
  );

  // Copy golden to top left corner.
  for (int x = 0; x < goldenWidth; x += 1) {
    for (int y = 0; y < goldenHeight; y += 1) {
      final goldenPixel = mismatch.golden!.image.getPixel(x, y);
      failureImage.setPixel(x, y, goldenPixel);
    }
  }

  // Copy screenshot to top right corner.
  for (int x = 0; x < screenshotWidth; x += 1) {
    for (int y = 0; y < screenshotHeight; y += 1) {
      final screenshotPixel = mismatch.screenshot!.image.getPixel(x, y);
      failureImage.setPixel(maxWidth + x, y, screenshotPixel);
    }
  }

  // Paint mismatch images.
  final absoluteDiffColor = ColorUint32.rgb(255, 255, 0);
  for (int x = 0; x < maxWidth; x += 1) {
    for (int y = 0; y < maxHeight; y += 1) {
      if (x >= goldenWidth || x >= screenshotWidth || y >= goldenHeight || y >= screenshotHeight) {
        // This pixel doesn't exist in the golden, or it doesn't exist in the
        // screenshot. Therefore, we have nothing to compare. Treat this pixel
        // as a max severity difference.

        // Paint this pixel in the absolute diff image.
        failureImage.setPixel(x, maxHeight + y, absoluteDiffColor);

        // Paint this pixel in the relative severity diff image.
        failureImage.setPixel(maxWidth + x, maxHeight + y, absoluteDiffColor);

        continue;
      }

      // Check if the screenshot matches the golden.
      final goldenPixel = mismatch.golden!.image.getPixel(x, y);
      final screenshotPixel = mismatch.screenshot!.image.getPixel(x, y);
      final pixelsMatch = goldenPixel == screenshotPixel;
      if (pixelsMatch) {
        continue;
      }

      // Paint this pixel in the absolute diff image.
      failureImage.setPixel(x, maxHeight + y, absoluteDiffColor);

      // Paint this pixel in the relative severity diff image.
      final mismatchPercent = calculateColorMismatchPercent(goldenPixel, screenshotPixel);
      final yellowAmount = ui.lerpDouble(0.2, 1.0, mismatchPercent)!;
      failureImage.setPixel(
        maxWidth + x,
        maxHeight + y,
        ColorUint32.rgb((255 * yellowAmount).round(), (255 * yellowAmount).round(), 0),
      );
    }
  }

  return failureImage;
}

/// Given a [report], generates a failure scene image and its OpenGolden
/// [SceneType.failure] metadata document describing all passes and failures.
Future<(Image, OpenGoldenDocument)> paintFailureScene(
  WidgetTester tester,
  GoldenSceneReport report, {
  OpenGoldenDocument? goldenDocument,
  Map<String, int> tolerances = const {},
}) async {
  final renderedFailures = <_RenderedFailureItem>[];

  for (final item in report.items) {
    final mismatch = item.mismatch;
    if (!(mismatch is WrongSizeGoldenMismatch || mismatch is PixelGoldenMismatch)) {
      // Missing candidates and extra candidates are handled separately.
      continue;
    }

    final golden = mismatch!.golden!;
    final candidate = mismatch.screenshot!;
    final absoluteDiff = _generateAbsoluteDiff(golden, candidate, mismatch);
    final relativeDiff = _generateRelativeDiff(golden, candidate, mismatch);

    final reportImage = await _layoutGoldenFailure(
      report: report,
      golden: golden.image,
      candidate: candidate.image,
      absoluteDiff: absoluteDiff,
      relativeDiff: relativeDiff,
    );
    final image = await _convertImagePackageToUiImage(reportImage);
    final pixels = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

    String description = item.metadata.metadata.description;
    if (mismatch is PixelGoldenMismatch) {
      description += " (${mismatch.mismatchPixelCount.toInt()}px, ${(mismatch.percent * 100).toStringAsFixed(2)}%)";
    } else if (mismatch is WrongSizeGoldenMismatch) {
      description += " (wrong size)";
    }

    final photo = GoldenSceneScreenshot(
      item.metadata.id,
      item.metadata.metadata.copyWith(description: description),
      reportImage,
      pixels,
    );

    renderedFailures.add(
      _RenderedFailureItem(
        item: item,
        mismatch: mismatch,
        photo: photo,
        goldenWidth: golden.image.width,
        goldenHeight: golden.image.height,
        candidateWidth: candidate.image.width,
        candidateHeight: candidate.image.height,
      ),
    );
  }

  return _layoutFailureScene(
    tester,
    report,
    renderedFailures,
    goldenDocument: goldenDocument,
    tolerances: tolerances,
  );
}

/// Builds an OpenGolden [SceneType.failure] document for a standalone 2x2
/// failure image (such as a per-photo `Timeline` failure PNG), where the 4
/// quadrants sit at `(0, 0)`, `(maxWidth, 0)`, `(0, maxHeight)`, and
/// `(maxWidth, maxHeight)`.
OpenGoldenDocument buildSingleFailureDocument({
  required String sceneDescription,
  required GoldenMismatch mismatch,
  required double devicePixelRatio,
  OpenGoldenDocument? goldenDocument,
  int tolerancePx = 0,
}) {
  final golden = mismatch.golden!;
  final candidate = mismatch.screenshot!;
  final entry = _buildMismatchFailureEntry(
    id: golden.id,
    description: golden.metadata.description,
    mismatch: mismatch,
    originX: 0,
    originY: 0,
    goldenWidth: golden.image.width,
    goldenHeight: golden.image.height,
    candidateWidth: candidate.image.width,
    candidateHeight: candidate.image.height,
    gap: 0,
    goldenDocument: goldenDocument,
    tolerancePx: tolerancePx,
  );

  return OpenGoldenDocument(
    sceneType: SceneType.failure,
    description: sceneDescription,
    generator: openGoldenGenerator,
    environment: Environment(
      hostOs: Platform.operatingSystem,
      devicePixelRatio: devicePixelRatio,
    ),
    failures: [entry],
  );
}

/// Generates a single image that shows all the golden failures along with its
/// OpenGolden [SceneType.failure] metadata document.
Future<(Image, OpenGoldenDocument)> _layoutFailureScene(
  WidgetTester tester,
  GoldenSceneReport report,
  List<_RenderedFailureItem> renderedFailures, {
  OpenGoldenDocument? goldenDocument,
  Map<String, int> tolerances = const {},
}) async {
  final renderablePhotos = <GoldenSceneScreenshot, GlobalKey>{};
  for (final rendered in renderedFailures) {
    renderablePhotos[rendered.photo] = GlobalKey();
  }

  final layout = RowSceneLayout(
    itemDecorator: _itemDecorator,
  );

  final sceneKey = GlobalKey();
  final scene = GoldenSceneBounds(
    child: IntrinsicWidth(
      child: IntrinsicHeight(
        child: material.Builder(
          key: sceneKey,
          builder: (context) {
            return layout.build(
              tester,
              context,
              SceneLayoutContent(goldens: renderablePhotos),
            );
          },
        ),
      ),
    ),
  );
  await tester.pumpWidgetAndAdjustWindow(scene);

  for (final entry in renderablePhotos.entries) {
    await precacheImage(
      MemoryImage(entry.key.pngBytes),
      tester.element(find.byKey(entry.value)),
    );
  }

  await tester.pumpAndSettle();

  final uiImage = await captureImage(find.byKey(sceneKey).evaluate().single);
  final bytes = await uiImage.toByteData(format: ui.ImageByteFormat.rawRgba);
  final failureImage = Image.fromBytes(
    width: uiImage.width,
    height: uiImage.height,
    bytes: bytes!.buffer,
    order: ChannelOrder.rgba,
  );

  final sceneRenderObject = sceneKey.currentContext!.findRenderObject();

  final passes = <ImageEntry>[
    for (final item in report.items)
      if (item.status == GoldenTestStatus.success)
        ImageEntry(
          id: item.metadata.id,
          description: item.metadata.metadata.description,
          environment: Environment(
            simulatedPlatform: targetPlatformToOpenGolden(item.metadata.metadata.simulatedPlatform),
          ),
        ),
  ];

  final failures = <FailureEntry>[
    for (final rendered in renderedFailures)
      () {
        final photoKey = renderablePhotos[rendered.photo]!;
        final origin = (photoKey.currentContext!.findRenderObject() as RenderBox).localToGlobal(
          Offset.zero,
          ancestor: sceneRenderObject,
        );
        return _buildMismatchFailureEntry(
          id: rendered.item.metadata.id,
          description: rendered.item.metadata.metadata.description,
          mismatch: rendered.mismatch,
          originX: origin.dx.round(),
          originY: origin.dy.round(),
          goldenWidth: rendered.goldenWidth,
          goldenHeight: rendered.goldenHeight,
          candidateWidth: rendered.candidateWidth,
          candidateHeight: rendered.candidateHeight,
          gap: _galleryFailureQuadrantGap,
          goldenDocument: goldenDocument,
          tolerancePx: tolerances[rendered.item.metadata.id] ?? 0,
        );
      }(),
    for (final missing in report.missingCandidates)
      FailureEntry(
        id: missing.golden!.id,
        description: missing.golden!.metadata.description,
        reason: FailureReason.missingCandidate,
        message: missing.describe,
      ),
    for (final extra in report.extraCandidates)
      FailureEntry(
        id: extra.screenshot!.id,
        description: extra.screenshot!.metadata.description,
        reason: FailureReason.extraCandidate,
        message: extra.describe,
      ),
  ];

  final document = OpenGoldenDocument(
    sceneType: SceneType.failure,
    description: report.metadata.description,
    generator: openGoldenGenerator,
    environment: Environment(
      hostOs: Platform.operatingSystem,
      devicePixelRatio: tester.view.devicePixelRatio,
    ),
    passes: passes.isNotEmpty ? passes : null,
    failures: failures.isNotEmpty ? failures : null,
  );

  return (failureImage, document);
}

FailureEntry _buildMismatchFailureEntry({
  required String id,
  required String description,
  required GoldenMismatch mismatch,
  required int originX,
  required int originY,
  required int goldenWidth,
  required int goldenHeight,
  required int candidateWidth,
  required int candidateHeight,
  required int gap,
  required OpenGoldenDocument? goldenDocument,
  required int tolerancePx,
}) {
  final maxWidth = max(goldenWidth, candidateWidth);
  final maxHeight = max(goldenHeight, candidateHeight);

  final goldenBounds = PixelRect(
    x: originX,
    y: originY,
    width: goldenWidth,
    height: goldenHeight,
  );
  final candidateBounds = PixelRect(
    x: originX + maxWidth + gap,
    y: originY,
    width: candidateWidth,
    height: candidateHeight,
  );
  final diffAbsoluteBounds = PixelRect(
    x: originX,
    y: originY + maxHeight + gap,
    width: maxWidth,
    height: maxHeight,
  );
  final diffRelativeBounds = PixelRect(
    x: originX + maxWidth + gap,
    y: originY + maxHeight + gap,
    width: maxWidth,
    height: maxHeight,
  );

  final goldenEnvironment = _resolveGoldenEnvironment(
    id: id,
    goldenDocument: goldenDocument,
    fallbackPlatform: mismatch.golden!.metadata.simulatedPlatform,
  );
  final candidateEnvironment = Environment(
    hostOs: Platform.operatingSystem,
    simulatedPlatform: targetPlatformToOpenGolden(mismatch.screenshot!.metadata.simulatedPlatform),
  );

  if (mismatch is PixelGoldenMismatch) {
    final totalPixels = mismatch.totalPixelCount;
    final tolerance = totalPixels > 0 ? (tolerancePx / totalPixels).clamp(0.0, 1.0) : null;
    return FailureEntry(
      id: id,
      description: description,
      reason: FailureReason.pixelMismatch,
      diffPixels: mismatch.mismatchPixelCount,
      totalPixels: totalPixels,
      diffRatio: mismatch.percent.clamp(0.0, 1.0),
      tolerance: tolerance,
      message: mismatch.describe,
      golden: ImageEntry(bounds: goldenBounds, environment: goldenEnvironment),
      candidate: ImageEntry(bounds: candidateBounds, environment: candidateEnvironment),
      diffAbsolute: ImageEntry(bounds: diffAbsoluteBounds),
      diffRelative: ImageEntry(bounds: diffRelativeBounds),
    );
  }

  if (mismatch is WrongSizeGoldenMismatch) {
    return FailureEntry(
      id: id,
      description: description,
      reason: FailureReason.sizeMismatch,
      expectedSize: PixelSize(width: goldenWidth, height: goldenHeight),
      actualSize: PixelSize(width: candidateWidth, height: candidateHeight),
      message: mismatch.describe,
      golden: ImageEntry(bounds: goldenBounds, environment: goldenEnvironment),
      candidate: ImageEntry(bounds: candidateBounds, environment: candidateEnvironment),
      diffAbsolute: ImageEntry(bounds: diffAbsoluteBounds),
      diffRelative: ImageEntry(bounds: diffRelativeBounds),
    );
  }

  return FailureEntry(
    id: id,
    description: description,
    reason: FailureReason.other,
    message: mismatch.describe,
    golden: ImageEntry(bounds: goldenBounds, environment: goldenEnvironment),
    candidate: ImageEntry(bounds: candidateBounds, environment: candidateEnvironment),
    diffAbsolute: ImageEntry(bounds: diffAbsoluteBounds),
    diffRelative: ImageEntry(bounds: diffRelativeBounds),
  );
}

Environment _resolveGoldenEnvironment({
  required String id,
  required OpenGoldenDocument? goldenDocument,
  required TargetPlatform fallbackPlatform,
}) {
  if (goldenDocument != null) {
    final goldens = goldenDocument.goldens;
    if (goldens != null) {
      for (final entry in goldens) {
        if (entry.id == id) {
          final effective = goldenDocument.effectiveEnvironmentFor(entry);
          if (effective != null) {
            return effective;
          }
          break;
        }
      }
    }
    if (goldenDocument.environment != null) {
      return goldenDocument.environment!;
    }
  }

  return Environment(
    simulatedPlatform: targetPlatformToOpenGolden(fallbackPlatform),
  );
}

class _RenderedFailureItem {
  const _RenderedFailureItem({
    required this.item,
    required this.mismatch,
    required this.photo,
    required this.goldenWidth,
    required this.goldenHeight,
    required this.candidateWidth,
    required this.candidateHeight,
  });

  final GoldenReport item;
  final GoldenMismatch mismatch;
  final GoldenSceneScreenshot photo;
  final int goldenWidth;
  final int goldenHeight;
  final int candidateWidth;
  final int candidateHeight;
}

/// Generates a single image that shows the golden, the candidate, and the
/// absolute and relative differences between them.
Future<Image> _layoutGoldenFailure({
  required GoldenSceneReport report,
  required Image golden,
  required Image candidate,
  required Image absoluteDiff,
  required Image relativeDiff,
}) async {
  final maxWidth = max(golden.width, candidate.width);
  final maxHeight = max(golden.height, candidate.height);
  const gap = _galleryFailureQuadrantGap;

  final image = Image(
    width: maxWidth * 2 + gap,
    height: maxHeight * 2 + gap,
  );

  final white = ColorUint32.rgb(255, 255, 255);
  for (int x = 0; x < image.width; x += 1) {
    for (int y = 0; y < image.height; y += 1) {
      image.setPixel(x, y, white);
    }
  }

  // Copy golden to top left corner.
  _drawImage(
    source: golden,
    destination: image,
    x: 0,
    y: 0,
  );

  // Copy screenshot to top right corner.
  _drawImage(
    source: candidate,
    destination: image,
    x: maxWidth + gap,
    y: 0,
  );

  // Copy absolute diff to bottom left corner.
  final diffY = maxHeight + gap;
  _drawImage(
    source: absoluteDiff,
    destination: image,
    x: 0,
    y: diffY,
  );

  // Copy relative diff to bottom right corner.
  _drawImage(
    source: relativeDiff,
    destination: image,
    x: maxWidth + gap,
    y: diffY,
  );

  return image;
}

/// Generates an image that shows the absolute differences between the golden
/// and the candidate images.
Image _generateAbsoluteDiff(
  GoldenSceneScreenshot golden,
  GoldenSceneScreenshot candidate,
  GoldenMismatch mismatch,
) {
  final maxWidth = max(golden.image.width, candidate.image.width);
  final maxHeight = max(golden.image.height, candidate.image.height);

  final failureImage = Image(width: maxWidth, height: maxHeight);
  _paintAbsoluteDiff(
    destination: failureImage,
    originX: 0,
    originY: 0,
    golden: golden,
    candidate: candidate,
  );

  return failureImage;
}

/// Paints the absolute differences between the golden and candidate images
/// into the [destination] image at the specified [originX] and [originY].
void _paintAbsoluteDiff({
  required Image destination,
  required int originX,
  required int originY,
  required GoldenSceneScreenshot golden,
  required GoldenSceneScreenshot candidate,
}) {
  final maxWidth = max(golden.image.width, candidate.image.width);
  final maxHeight = max(golden.image.height, candidate.image.height);

  // Paint mismatch images.
  final absoluteDiffColor = ColorUint32.rgb(255, 255, 0);
  for (int x = 0; x < maxWidth; x += 1) {
    for (int y = 0; y < maxHeight; y += 1) {
      if (x >= golden.image.width ||
          x >= candidate.image.width ||
          y >= golden.image.height ||
          y >= candidate.image.height) {
        // This pixel doesn't exist in the golden, or it doesn't exist in the
        // screenshot. Therefore, we have nothing to compare. Treat this pixel
        // as a max severity difference.

        // Paint this pixel in the absolute diff image.
        destination.setPixel(originX + x, originY + y, absoluteDiffColor);

        continue;
      }

      // Check if the screenshot matches the golden.
      final goldenPixel = golden.image.getPixel(x, y);
      final screenshotPixel = candidate.image.getPixel(x, y);
      final pixelsMatch = goldenPixel == screenshotPixel;
      if (pixelsMatch) {
        continue;
      }

      // Paint this pixel in the absolute diff image.
      destination.setPixel(originX + x, originY + y, absoluteDiffColor);
    }
  }
}

/// Generates an image that shows the relative differences between the golden
/// and the candidate images.
Image _generateRelativeDiff(
  GoldenSceneScreenshot golden,
  GoldenSceneScreenshot candidate,
  GoldenMismatch mismatch,
) {
  final maxWidth = max(golden.image.width, candidate.image.width);
  final maxHeight = max(golden.image.height, candidate.image.height);

  final failureImage = Image(width: maxWidth, height: maxHeight);
  _paintRelativeDiff(
    destination: failureImage,
    originX: 0,
    originY: 0,
    golden: golden,
    candidate: candidate,
  );

  return failureImage;
}

/// Paints the relative differences between the golden and candidate images
/// into the [destination] image at the specified [originX] and [originY].
void _paintRelativeDiff({
  required Image destination,
  required int originX,
  required int originY,
  required GoldenSceneScreenshot golden,
  required GoldenSceneScreenshot candidate,
}) {
  final maxWidth = max(golden.image.width, candidate.image.width);
  final maxHeight = max(golden.image.height, candidate.image.height);

  // Paint mismatch images.
  final absoluteDiffColor = ColorUint32.rgb(255, 255, 0);
  for (int x = 0; x < maxWidth; x += 1) {
    for (int y = 0; y < maxHeight; y += 1) {
      if (x >= golden.image.width ||
          x >= candidate.image.width ||
          y >= golden.image.height ||
          y >= candidate.image.height) {
        // This pixel doesn't exist in the golden, or it doesn't exist in the
        // screenshot. Therefore, we have nothing to compare. Treat this pixel
        // as a max severity difference.
        destination.setPixel(originX + x, originY + y, absoluteDiffColor);

        continue;
      }

      // Check if the screenshot matches the golden.
      final goldenPixel = golden.image.getPixel(x, y);
      final screenshotPixel = candidate.image.getPixel(x, y);
      final pixelsMatch = goldenPixel == screenshotPixel;
      if (pixelsMatch) {
        continue;
      }

      final mismatchPercent = calculateColorMismatchPercent(goldenPixel, screenshotPixel);
      final yellowAmount = ui.lerpDouble(0.2, 1.0, mismatchPercent)!;
      destination.setPixel(
        originX + x,
        originY + y,
        ColorUint32.rgb((255 * yellowAmount).round(), (255 * yellowAmount).round(), 0),
      );
    }
  }
}

/// Draws the [source] image onto the [destination] image at the specified
/// [x] and [y] coordinates.
void _drawImage({
  required Image source,
  required Image destination,
  required int x,
  required int y,
}) {
  for (int i = 0; i < source.width; i += 1) {
    for (int j = 0; j < source.height; j += 1) {
      final pixel = source.getPixel(i, j);
      destination.setPixel(x + i, y + j, pixel);
    }
  }
}

/// Converts an [Image] from the image package to a [ui.Image].
Future<ui.Image> _convertImagePackageToUiImage(Image image) async {
  final pixels = image.getBytes(order: ChannelOrder.rgba);

  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    image.width,
    image.height,
    ui.PixelFormat.rgba8888,
    (ui.Image img) => completer.complete(img),
  );
  return completer.future;
}

class GoldenFailurePhoto {
  const GoldenFailurePhoto({
    required this.description,
    required this.pixels,
  });

  final String description;
  final Image pixels;
}

Widget _itemDecorator(
  BuildContext context,
  GoldenScreenshotMetadata metadata,
  Widget content,
) {
  return Padding(
    padding: const EdgeInsets.all(24),
    child: IntrinsicWidth(
      child: PixelSnapColumn(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PixelSnapRow(
            children: [
              Expanded(child: Text('Golden')),
              Expanded(child: Text('Candidate')),
            ],
          ),
          PixelSnapCenter(
            child: content,
          ),
          PixelSnapRow(
            children: [
              Expanded(child: Text('Absolute Diff')),
              Expanded(child: Text('Relative Diff')),
            ],
          ),
          const material.Divider(),
          Expanded(
            child: Text(metadata.description),
          ),
        ],
      ),
    ),
  );
}
