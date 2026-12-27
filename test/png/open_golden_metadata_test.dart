import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test_goldens/flutter_test_goldens.dart';
import 'package:flutter_test_goldens/src/png/open_golden_metadata.dart';
import 'package:image/image.dart' as img;
import 'package:open_golden/open_golden.dart';
import 'package:path/path.dart' as path;

const _red = Color(0xFFFF0000);
const _green = Color(0xFF00FF00);
const _blue = Color(0xFF0000FF);

void main() {
  group("OpenGolden metadata >", () {
    group("model conversion >", () {
      test("round-trips GoldenSceneMetadata through OpenGoldenDocument for all TargetPlatforms", () {
        final original = GoldenSceneMetadata(
          description: "Platform Gallery",
          images: [
            for (var i = 0; i < TargetPlatform.values.length; i += 1)
              GoldenImageMetadata(
                id: "item_$i",
                metadata: GoldenScreenshotMetadata(
                  description: "Item $i (${TargetPlatform.values[i].name})",
                  simulatedPlatform: TargetPlatform.values[i],
                ),
                topLeft: ui.Offset(i * 10.0, 5.0),
                size: const ui.Size(10, 20),
              ),
          ],
        );

        final document = original.toOpenGoldenDocument(
          environment: const Environment(hostOs: 'macos', devicePixelRatio: 1.0),
        );

        expect(document.sceneType, SceneType.golden);
        expect(document.description, "Platform Gallery");
        expect(document.generator, openGoldenGenerator);
        expect(document.environment?.hostOs, 'macos');
        expect(document.goldens!.length, TargetPlatform.values.length);
        // Verify canonical lowercase OpenGolden platform names (e.g., "ios", "macos").
        expect(
          document.goldens!.map((e) => e.environment?.simulatedPlatform).toList(),
          TargetPlatform.values.map((p) => p.name.toLowerCase()).toList(),
        );

        final roundTripped = GoldenSceneMetadata.fromOpenGoldenDocument(document);
        expect(roundTripped.description, original.description);
        expect(roundTripped.images.length, original.images.length);
        for (var i = 0; i < original.images.length; i += 1) {
          expect(roundTripped.images[i].id, original.images[i].id);
          expect(roundTripped.images[i].metadata.description, original.images[i].metadata.description);
          expect(roundTripped.images[i].metadata.simulatedPlatform, original.images[i].metadata.simulatedPlatform);
          expect(roundTripped.images[i].topLeft, original.images[i].topLeft);
          expect(roundTripped.images[i].size, original.images[i].size);
        }
      });

      test("uses PNG canvas size when single OpenGolden entry omits bounds", () {
        const document = OpenGoldenDocument(
          sceneType: SceneType.golden,
          description: "Single shot",
          environment: Environment(simulatedPlatform: 'ios'),
          goldens: [
            ImageEntry(id: 'only', description: 'Only shot'),
          ],
        );

        final metadata = GoldenSceneMetadata.fromOpenGoldenDocument(
          document,
          canvasSize: const PixelSize(width: 200, height: 100),
        );

        expect(metadata.images.length, 1);
        expect(metadata.images.single.id, 'only');
        expect(metadata.images.single.topLeft, ui.Offset.zero);
        expect(metadata.images.single.size, const ui.Size(200, 100));
        expect(metadata.images.single.metadata.simulatedPlatform, TargetPlatform.iOS);
      });

      test("handles minimal single-shot OpenGolden document without goldens array", () {
        const document = OpenGoldenDocument(
          sceneType: SceneType.golden,
          name: "Minimal",
        );

        final metadata = GoldenSceneMetadata.fromOpenGoldenDocument(
          document,
          canvasSize: const PixelSize(width: 64, height: 32),
        );

        expect(metadata.description, "Minimal");
        expect(metadata.images.length, 1);
        expect(metadata.images.single.id, "Minimal");
        expect(metadata.images.single.topLeft, ui.Offset.zero);
        expect(metadata.images.single.size, const ui.Size(64, 32));
      });
    });

    group("PNG read/write and legacy fallback >", () {
      test("writes and reads OpenGolden chunks losslessly", () {
        final plainPng = _solidPngBytes(width: 20, height: 10, r: 255, g: 0, b: 0);
        expect(readOpenGoldenOrLegacyScene(plainPng), isNull);

        const document = OpenGoldenDocument(
          sceneType: SceneType.golden,
          description: "Test Scene",
          generator: openGoldenGenerator,
          goldens: [
            ImageEntry(
              id: "first",
              description: "First",
              bounds: PixelRect(x: 0, y: 0, width: 10, height: 10),
              environment: Environment(simulatedPlatform: "ios"),
            ),
            ImageEntry(
              id: "second",
              description: "Second",
              bounds: PixelRect(x: 10, y: 0, width: 10, height: 10),
              environment: Environment(simulatedPlatform: "android"),
            ),
          ],
        );

        final written = writeOpenGoldenScene(plainPng, document);
        expect(OpenGolden.hasMetadata(written), isTrue);
        expect(OpenGolden.read(written), document);
        expect(readOpenGoldenOrLegacyScene(written), document);
      });

      test("falls back to reading legacy flutter_test_goldens iTXt chunk and ignores unrelated iTXt chunks", () {
        final plainPng = _solidPngBytes(width: 20, height: 10, r: 0, g: 128, b: 255);
        final withOtherITXt = _insertRawITXtChunk(plainPng, "XML:com.adobe.xmp", "<xmp/>");
        final legacyJson = jsonEncode({
          "description": "Legacy Scene",
          "images": [
            {
              "id": "1",
              "metadata": {"description": "1", "simulatedPlatform": "iOS"},
              "topLeft": {"x": 0.0, "y": 0.0},
              "size": {"width": 10.0, "height": 10.0},
            },
            {
              // Duplicate ID as previously produced by Timeline.takePhotos called twice.
              "id": "1",
              "metadata": {"description": "1", "simulatedPlatform": "macOS"},
              "topLeft": {"x": 10.0, "y": 0.0},
              "size": {"width": 10.0, "height": 10.0},
            },
          ],
        });
        final legacyPng = _insertRawITXtChunk(withOtherITXt, "flutter_test_goldens", legacyJson);

        expect(OpenGolden.hasMetadata(legacyPng), isFalse);

        final doc = readOpenGoldenOrLegacyScene(legacyPng);
        expect(doc, isNotNull);
        expect(doc!.sceneType, SceneType.golden);
        expect(doc.description, "Legacy Scene");
        expect(doc.goldens!.map((e) => e.id).toList(), ["1", "1_2"]);
        expect(doc.goldens![0].environment?.simulatedPlatform, "ios");
        expect(doc.goldens![1].environment?.simulatedPlatform, "macos");
        expect(doc.goldens![0].bounds, const PixelRect(x: 0, y: 0, width: 10, height: 10));
        expect(doc.goldens![1].bounds, const PixelRect(x: 10, y: 0, width: 10, height: 10));
      });

      test("rejects non-golden OpenGolden scenes in readGoldenSceneFromFile", () {
        final dir = Directory.systemTemp.createTempSync("open_golden_failure_read_test");
        addTearDown(() => dir.deleteSync(recursive: true));

        final png = writeOpenGoldenScene(
          _solidPngBytes(width: 10, height: 10, r: 0, g: 0, b: 0),
          const OpenGoldenDocument(
            sceneType: SceneType.failure,
            failures: [FailureEntry(id: "a", reason: FailureReason.pixelMismatch)],
          ),
        );
        final file = File(path.join(dir.path, "failure.png"))..writeAsBytesSync(png);

        expect(() => readGoldenSceneFromFile(file), throwsException);
      });
    });

    group("migrated repository golden PNGs >", () {
      test("all test_goldens scene PNGs carry valid OpenGolden metadata", () {
        final testGoldensDir = Directory("test_goldens");
        final pngFiles = testGoldensDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.toLowerCase().endsWith(".png"))
            .toList();

        var openGoldenCount = 0;
        for (final file in pngFiles) {
          final bytes = file.readAsBytesSync();
          // Every PNG must pass OpenGolden container validation (plain PNGs are valid).
          OpenGolden.validatePng(bytes);

          final doc = OpenGolden.read(bytes);
          if (doc != null) {
            expect(doc.sceneType, SceneType.golden, reason: "Expected golden scene in ${file.path}");
            expect(doc.goldens, isNotEmpty, reason: "Expected non-empty goldens in ${file.path}");
            openGoldenCount += 1;
          }
        }

        expect(openGoldenCount, greaterThanOrEqualTo(20));
      });
    });

    group("end-to-end Gallery OpenGolden integration >", () {
      testGoldenScene("writes OpenGolden golden and failure metadata with sub-image bounds", (tester) async {
        final tempDir = Directory.systemTemp.createTempSync("ftg_gallery_open_golden_test");
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final previousComparator = goldenFileComparator;
        final previousAutoUpdate = autoUpdateGoldenFiles;
        goldenFileComparator = LocalFileComparator(Uri.file(path.join(tempDir.path, "test.dart")));
        addTearDown(() {
          goldenFileComparator = previousComparator;
          autoUpdateGoldenFiles = previousAutoUpdate;
        });

        // 1. Generate golden scene.
        autoUpdateGoldenFiles = true;
        await Gallery(
          "Color Boxes",
          directory: Directory("."),
          fileName: "color_boxes",
          layout: RowSceneLayout(),
        )
            .itemFromWidget(
              id: "pass_box",
              description: "Passing Box",
              platform: TargetPlatform.iOS,
              widget: const SizedBox(width: 20, height: 20, child: ColoredBox(color: _green)),
            )
            .itemFromWidget(
              id: "fail_box",
              description: "Failing Box",
              platform: TargetPlatform.android,
              tolerancePx: 2,
              widget: const SizedBox(width: 20, height: 20, child: ColoredBox(color: _red)),
            )
            .run(tester);

        final goldenFile = File(path.join(tempDir.path, "color_boxes.png"));
        expect(goldenFile.existsSync(), isTrue);

        final goldenBytes = goldenFile.readAsBytesSync();
        expect(OpenGolden.hasMetadata(goldenBytes), isTrue);

        final goldenDoc = OpenGolden.read(goldenBytes)!;
        expect(goldenDoc.sceneType, SceneType.golden);
        expect(goldenDoc.description, "Color Boxes");
        expect(goldenDoc.generator, openGoldenGenerator);
        expect(goldenDoc.environment?.hostOs, Platform.operatingSystem);
        expect(goldenDoc.environment?.devicePixelRatio, 1.0);
        expect(goldenDoc.goldens!.map((e) => e.id).toList(), ["pass_box", "fail_box"]);
        expect(goldenDoc.goldens![0].environment?.simulatedPlatform, "ios");
        expect(goldenDoc.goldens![1].environment?.simulatedPlatform, "android");
        expect(goldenDoc.goldens![0].bounds!.width, 20);
        expect(goldenDoc.goldens![0].bounds!.height, 20);

        // 2. Compare matching candidates -> passes.
        autoUpdateGoldenFiles = false;
        await Gallery(
          "Color Boxes",
          directory: Directory("."),
          fileName: "color_boxes",
          layout: RowSceneLayout(),
        )
            .itemFromWidget(
              id: "pass_box",
              description: "Passing Box",
              platform: TargetPlatform.iOS,
              widget: const SizedBox(width: 20, height: 20, child: ColoredBox(color: _green)),
            )
            .itemFromWidget(
              id: "fail_box",
              description: "Failing Box",
              platform: TargetPlatform.android,
              tolerancePx: 2,
              widget: const SizedBox(width: 20, height: 20, child: ColoredBox(color: _red)),
            )
            .run(tester);

        // 3. Compare with a pixel mismatch -> writes OpenGolden SceneType.failure PNG.
        Object? failureError;
        try {
          await Gallery(
            "Color Boxes",
            directory: Directory("."),
            fileName: "color_boxes",
            layout: RowSceneLayout(),
          )
              .itemFromWidget(
                id: "pass_box",
                description: "Passing Box",
                platform: TargetPlatform.iOS,
                widget: const SizedBox(width: 20, height: 20, child: ColoredBox(color: _green)),
              )
              .itemFromWidget(
                id: "fail_box",
                description: "Failing Box",
                platform: TargetPlatform.android,
                tolerancePx: 2,
                widget: const SizedBox(width: 20, height: 20, child: ColoredBox(color: _blue)),
              )
              .run(tester);
        } catch (e) {
          failureError = e;
        }
        expect(failureError, isA<TestFailure>());

        final failureFile = File(path.join(tempDir.path, "failures", "failure_color_boxes.png"));
        expect(failureFile.existsSync(), isTrue);

        final failureBytes = failureFile.readAsBytesSync();
        expect(OpenGolden.hasMetadata(failureBytes), isTrue);

        final failureDoc = OpenGolden.read(failureBytes)!;
        expect(failureDoc.sceneType, SceneType.failure);
        expect(failureDoc.description, "Color Boxes");
        expect(failureDoc.generator, openGoldenGenerator);
        expect(failureDoc.passes?.map((p) => p.id).toList(), ["pass_box"]);
        expect(failureDoc.failures?.length, 1);

        final failure = failureDoc.failures!.single;
        expect(failure.id, "fail_box");
        expect(failure.description, "Failing Box");
        expect(failure.reason, FailureReason.pixelMismatch);
        expect(failure.diffPixels, 400);
        expect(failure.totalPixels, 400);
        expect(failure.diffRatio, 1.0);
        expect(failure.tolerance, closeTo(2 / 400, 1e-9));
        expect(failure.message, isNotEmpty);

        // Verify all 4 sub-image bounds exist and have expected dimensions and colors.
        expect(failure.golden?.bounds?.width, 20);
        expect(failure.golden?.bounds?.height, 20);
        expect(failure.candidate?.bounds?.width, 20);
        expect(failure.candidate?.bounds?.height, 20);
        expect(failure.diffAbsolute?.bounds?.width, 20);
        expect(failure.diffAbsolute?.bounds?.height, 20);
        expect(failure.diffRelative?.bounds?.width, 20);
        expect(failure.diffRelative?.bounds?.height, 20);

        final decodedFailure = img.decodePng(failureBytes)!;
        final goldenPixel = decodedFailure.getPixel(
          failure.golden!.bounds!.x + 10,
          failure.golden!.bounds!.y + 10,
        );
        expect(goldenPixel.r, greaterThan(200));
        expect(goldenPixel.b, lessThan(100));

        final candidatePixel = decodedFailure.getPixel(
          failure.candidate!.bounds!.x + 10,
          failure.candidate!.bounds!.y + 10,
        );
        expect(candidatePixel.b, greaterThan(200));
        expect(candidatePixel.r, lessThan(100));

        final diffAbsolutePixel = decodedFailure.getPixel(
          failure.diffAbsolute!.bounds!.x + 10,
          failure.diffAbsolute!.bounds!.y + 10,
        );
        expect(diffAbsolutePixel.r, greaterThan(200));
        expect(diffAbsolutePixel.g, greaterThan(200));
        expect(diffAbsolutePixel.b, lessThan(100));

        final diffRelativePixel = decodedFailure.getPixel(
          failure.diffRelative!.bounds!.x + 10,
          failure.diffRelative!.bounds!.y + 10,
        );
        expect(diffRelativePixel.r, greaterThan(100));
        expect(diffRelativePixel.g, greaterThan(100));
        expect(diffRelativePixel.b, lessThan(50));
      });

      testGoldenScene("writes OpenGolden sizeMismatch metadata with expectedSize and actualSize", (tester) async {
        final tempDir = Directory.systemTemp.createTempSync("ftg_gallery_size_mismatch_test");
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final previousComparator = goldenFileComparator;
        final previousAutoUpdate = autoUpdateGoldenFiles;
        goldenFileComparator = LocalFileComparator(Uri.file(path.join(tempDir.path, "test.dart")));
        addTearDown(() {
          goldenFileComparator = previousComparator;
          autoUpdateGoldenFiles = previousAutoUpdate;
        });

        autoUpdateGoldenFiles = true;
        await Gallery(
          "Resized Box",
          directory: Directory("."),
          fileName: "resized_box",
          layout: RowSceneLayout(),
        )
            .itemFromWidget(
              id: "box",
              description: "Box",
              widget: const SizedBox(width: 20, height: 16, child: ColoredBox(color: _red)),
            )
            .run(tester);

        autoUpdateGoldenFiles = false;
        Object? failureError;
        try {
          await Gallery(
            "Resized Box",
            directory: Directory("."),
            fileName: "resized_box",
            layout: RowSceneLayout(),
          )
              .itemFromWidget(
                id: "box",
                description: "Box",
                widget: const SizedBox(width: 30, height: 24, child: ColoredBox(color: _blue)),
              )
              .run(tester);
        } catch (e) {
          failureError = e;
        }
        expect(failureError, isA<TestFailure>());

        final failureFile = File(path.join(tempDir.path, "failures", "failure_resized_box.png"));
        expect(failureFile.existsSync(), isTrue);

        final failureDoc = OpenGolden.read(failureFile.readAsBytesSync())!;
        expect(failureDoc.sceneType, SceneType.failure);
        expect(failureDoc.failures?.length, 1);

        final failure = failureDoc.failures!.single;
        expect(failure.id, "box");
        expect(failure.reason, FailureReason.sizeMismatch);
        expect(failure.expectedSize, const PixelSize(width: 20, height: 16));
        expect(failure.actualSize, const PixelSize(width: 30, height: 24));
        expect(failure.golden?.bounds?.width, 20);
        expect(failure.golden?.bounds?.height, 16);
        expect(failure.candidate?.bounds?.width, 30);
        expect(failure.candidate?.bounds?.height, 24);
        expect(failure.diffAbsolute?.bounds?.width, 30);
        expect(failure.diffAbsolute?.bounds?.height, 24);
        expect(failure.diffRelative?.bounds?.width, 30);
        expect(failure.diffRelative?.bounds?.height, 24);
      });
    });

    group("end-to-end Timeline OpenGolden integration >", () {
      testGoldenScene("writes OpenGolden golden (with deduplicated IDs) and failure metadata", (tester) async {
        final tempDir = Directory.systemTemp.createTempSync("ftg_timeline_open_golden_test");
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final previousComparator = goldenFileComparator;
        final previousAutoUpdate = autoUpdateGoldenFiles;
        goldenFileComparator = LocalFileComparator(Uri.file(path.join(tempDir.path, "test.dart")));
        addTearDown(() {
          goldenFileComparator = previousComparator;
          autoUpdateGoldenFiles = previousAutoUpdate;
        });

        // 1. Generate timeline golden with repeated takePhotos descriptions ("1", "2" twice).
        autoUpdateGoldenFiles = true;
        await Timeline(
          "Repeated Steps",
          directory: Directory("."),
          fileName: "repeated_timeline",
          itemScaffold: minimalTimelineItemScaffold,
          layout: RowSceneLayout(),
        )
            .setupWithWidget(const SizedBox(width: 16, height: 16, child: ColoredBox(color: _red)))
            .takePhotos(2, Duration.zero)
            .takePhotos(2, Duration.zero)
            .run(tester);

        final goldenFile = File(path.join(tempDir.path, "repeated_timeline.png"));
        expect(goldenFile.existsSync(), isTrue);

        final goldenBytes = goldenFile.readAsBytesSync();
        expect(OpenGolden.hasMetadata(goldenBytes), isTrue);

        final goldenDoc = OpenGolden.read(goldenBytes)!;
        expect(goldenDoc.sceneType, SceneType.golden);
        expect(goldenDoc.description, "Repeated Steps");
        expect(goldenDoc.generator, openGoldenGenerator);
        expect(goldenDoc.goldens!.map((e) => e.id).toList(), ["1", "2", "1_2", "2_2"]);
        expect(goldenDoc.goldens!.map((e) => e.description).toList(), ["1", "2", "1", "2"]);

        // 2. Compare with a different color -> writes OpenGolden SceneType.failure on each failure PNG.
        autoUpdateGoldenFiles = false;
        Object? failureError;
        try {
          await Timeline(
            "Repeated Steps",
            directory: Directory("."),
            fileName: "repeated_timeline",
            itemScaffold: minimalTimelineItemScaffold,
            layout: RowSceneLayout(),
          )
              .setupWithWidget(const SizedBox(width: 16, height: 16, child: ColoredBox(color: _green)))
              .takePhotos(2, Duration.zero)
              .takePhotos(2, Duration.zero)
              .run(tester);
        } catch (e) {
          failureError = e;
        }
        expect(failureError, isA<Exception>());

        final failureFile = File(path.join(tempDir.path, "failures", "failure_repeated_timeline_1_2.png"));
        expect(failureFile.existsSync(), isTrue);

        final failureBytes = failureFile.readAsBytesSync();
        expect(OpenGolden.hasMetadata(failureBytes), isTrue);

        final failureDoc = OpenGolden.read(failureBytes)!;
        expect(failureDoc.sceneType, SceneType.failure);
        expect(failureDoc.description, "Repeated Steps");
        expect(failureDoc.generator, openGoldenGenerator);
        expect(failureDoc.failures?.length, 1);

        final failure = failureDoc.failures!.single;
        expect(failure.id, "1_2");
        expect(failure.description, "1");
        expect(failure.reason, FailureReason.pixelMismatch);
        expect(failure.diffPixels, 256);
        expect(failure.totalPixels, 256);
        expect(failure.diffRatio, 1.0);
        expect(failure.tolerance, 0.0);
        expect(failure.golden?.bounds, const PixelRect(x: 0, y: 0, width: 16, height: 16));
        expect(failure.candidate?.bounds, const PixelRect(x: 16, y: 0, width: 16, height: 16));
        expect(failure.diffAbsolute?.bounds, const PixelRect(x: 0, y: 16, width: 16, height: 16));
        expect(failure.diffRelative?.bounds, const PixelRect(x: 16, y: 16, width: 16, height: 16));
      });
    });
  });
}

Uint8List _solidPngBytes({
  required int width,
  required int height,
  required int r,
  required int g,
  required int b,
}) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y += 1) {
    for (var x = 0; x < width; x += 1) {
      image.setPixelRgba(x, y, r, g, b, 255);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _insertRawITXtChunk(Uint8List pngBytes, String keyword, String text) {
  final out = BytesBuilder(copy: false);
  out.add(Uint8List.sublistView(pngBytes, 0, 8));

  var offset = 8;
  while (offset + 12 <= pngBytes.length) {
    final length = ByteData.sublistView(pngBytes, offset, offset + 4).getUint32(0);
    final type = ascii.decode(Uint8List.sublistView(pngBytes, offset + 4, offset + 8));
    if (type == 'IEND') {
      final chunkData = BytesBuilder()
        ..add(ascii.encode(keyword))
        ..addByte(0)
        ..addByte(0)
        ..addByte(0)
        ..addByte(0)
        ..addByte(0)
        ..add(utf8.encode(text));
      final dataBytes = chunkData.toBytes();
      final typeBytes = ascii.encode('iTXt');

      final lenBytes = ByteData(4)..setUint32(0, dataBytes.length);
      final crcInput = BytesBuilder()
        ..add(typeBytes)
        ..add(dataBytes);
      final crcBytes = ByteData(4)..setUint32(0, _crc32(crcInput.toBytes()));

      out
        ..add(lenBytes.buffer.asUint8List())
        ..add(typeBytes)
        ..add(dataBytes)
        ..add(crcBytes.buffer.asUint8List());
    }
    out.add(Uint8List.sublistView(pngBytes, offset, offset + 12 + length));
    offset += 12 + length;
  }

  return out.toBytes();
}

int _crc32(Uint8List bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i += 1) {
      crc = (crc & 1) != 0 ? (0xEDB88320 ^ (crc >>> 1)) : (crc >>> 1);
    }
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}
