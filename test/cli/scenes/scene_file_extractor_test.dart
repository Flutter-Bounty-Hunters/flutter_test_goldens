import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test_goldens/src/scenes/scene_file_extractor.dart';
import 'package:image/image.dart';
import 'package:open_golden/open_golden.dart';
import 'package:path/path.dart' as path;

void main() {
  group("Scene file extractor >", () {
    group("extracting goldens from bytes >", () {
      test("returns each golden in scene order", () {
        final goldens = extractGoldensFromSceneBytes(_twoGoldenSceneBytes());

        expect(goldens.map((golden) => golden.order), [1, 2]);
        expect(goldens.map((golden) => golden.id), ["first", "second"]);
      });

      test("crops each golden's pixels", () {
        final goldens = extractGoldensFromSceneBytes(_twoGoldenSceneBytes());

        // The first golden is a 3x2 red region.
        final firstGolden = goldens[0].image;
        expect([firstGolden.width, firstGolden.height], [3, 2]);
        expect(_colorAt(firstGolden, 0, 0), [255, 0, 0]);
        expect(_colorAt(firstGolden, 2, 1), [255, 0, 0]);

        // The second golden is a differently sized 5x4 blue region, cropped from
        // a non-zero top-left offset within the scene.
        final secondGolden = goldens[1].image;
        expect([secondGolden.width, secondGolden.height], [5, 4]);
        expect(_colorAt(secondGolden, 0, 0), [0, 0, 255]);
        expect(_colorAt(secondGolden, 4, 3), [0, 0, 255]);
      });

      test("uses full canvas when single OpenGolden entry omits bounds", () {
        final image = Image(width: 4, height: 3);
        _fillRegion(image, left: 0, top: 0, width: 4, height: 3, red: 0, green: 255, blue: 0);
        final pngBytes = OpenGolden.write(
          Uint8List.fromList(encodePng(image)),
          const OpenGoldenDocument(
            sceneType: SceneType.golden,
            goldens: [ImageEntry(id: "full")],
          ),
        );

        final goldens = extractGoldensFromSceneBytes(pngBytes);

        expect(goldens.length, 1);
        expect(goldens.single.id, "full");
        expect([goldens.single.image.width, goldens.single.image.height], [4, 3]);
        expect(_colorAt(goldens.single.image, 0, 0), [0, 255, 0]);
      });

      test("returns nothing for an OpenGolden failure scene", () {
        final failurePng = OpenGolden.write(
          _plainPngBytes(),
          const OpenGoldenDocument(
            sceneType: SceneType.failure,
            failures: [
              FailureEntry(
                id: "first",
                reason: FailureReason.pixelMismatch,
              ),
            ],
          ),
        );

        expect(extractGoldensFromSceneBytes(failurePng), isEmpty);
      });

      test("falls back to legacy flutter_test_goldens metadata", () {
        final goldens = extractGoldensFromSceneBytes(_legacyTwoGoldenSceneBytes());

        expect(goldens.map((golden) => golden.order), [1, 2]);
        expect(goldens.map((golden) => golden.id), ["first", "second"]);
        expect([goldens[0].image.width, goldens[0].image.height], [3, 2]);
        expect(_colorAt(goldens[0].image, 0, 0), [255, 0, 0]);
        expect([goldens[1].image.width, goldens[1].image.height], [5, 4]);
        expect(_colorAt(goldens[1].image, 0, 0), [0, 0, 255]);
      });

      test("returns nothing for a PNG without scene metadata", () {
        expect(extractGoldensFromSceneBytes(_plainPngBytes()), isEmpty);
      });
    });

    group("extracting a scene file to images >", () {
      test("writes one file per golden next to the scene", () {
        final directory = Directory.systemTemp.createTempSync("scene_file_extractor_test");
        addTearDown(() => directory.deleteSync(recursive: true));
        final sceneFile = File(path.join(directory.path, "my_scene.png"))..writeAsBytesSync(_twoGoldenSceneBytes());

        final writtenFiles = extractSceneFileToImages(sceneFile);

        expect(writtenFiles.length, 2);
        expect(writtenFiles.every((file) => file.existsSync()), isTrue);
      });

      test("names files with scene name, order, and id", () {
        final directory = Directory.systemTemp.createTempSync("scene_file_extractor_test");
        addTearDown(() => directory.deleteSync(recursive: true));
        final sceneFile = File(path.join(directory.path, "my_scene.png"))..writeAsBytesSync(_twoGoldenSceneBytes());

        final writtenFiles = extractSceneFileToImages(sceneFile);

        expect(
          writtenFiles.map((file) => path.basename(file.path)),
          ["my_scene.01_first.png", "my_scene.02_second.png"],
        );
      });

      test("writes nothing for a PNG without scene metadata", () {
        final directory = Directory.systemTemp.createTempSync("scene_file_extractor_test");
        addTearDown(() => directory.deleteSync(recursive: true));
        final sceneFile = File(path.join(directory.path, "not_a_scene.png"))..writeAsBytesSync(_plainPngBytes());

        expect(extractSceneFileToImages(sceneFile), isEmpty);
        expect(directory.listSync().length, 1);
      });
    });
  });
}

/// Builds a golden scene PNG that contains two differently sized goldens: a
/// 3x2 red golden with ID "first" at (0, 0), and a 5x4 blue golden with ID
/// "second" at (3, 1), encoded with OpenGolden metadata.
Uint8List _twoGoldenSceneBytes() {
  final pngBytes = _twoGoldenRawPngBytes();
  const document = OpenGoldenDocument(
    sceneType: SceneType.golden,
    description: "Test Scene",
    goldens: [
      ImageEntry(
        id: "first",
        description: "first",
        bounds: PixelRect(x: 0, y: 0, width: 3, height: 2),
        environment: Environment(simulatedPlatform: "android"),
      ),
      ImageEntry(
        id: "second",
        description: "second",
        bounds: PixelRect(x: 3, y: 1, width: 5, height: 4),
        environment: Environment(simulatedPlatform: "android"),
      ),
    ],
  );

  return OpenGolden.write(pngBytes, document);
}

/// Builds the same two-golden scene PNG using the legacy `"flutter_test_goldens"`
/// iTXt chunk format to verify backward-compatible reading.
Uint8List _legacyTwoGoldenSceneBytes() {
  final pngBytes = _twoGoldenRawPngBytes();
  final legacyMetadata = {
    "description": "Test Scene",
    "images": [
      {
        "id": "first",
        "metadata": {"description": "first", "simulatedPlatform": "android"},
        "topLeft": {"x": 0, "y": 0},
        "size": {"width": 3, "height": 2},
      },
      {
        "id": "second",
        "metadata": {"description": "second", "simulatedPlatform": "android"},
        "topLeft": {"x": 3, "y": 1},
        "size": {"width": 5, "height": 4},
      },
    ],
  };

  return _insertRawITXtChunk(pngBytes, "flutter_test_goldens", jsonEncode(legacyMetadata));
}

Uint8List _twoGoldenRawPngBytes() {
  const firstWidth = 3;
  const firstHeight = 2;
  const secondLeft = firstWidth;
  const secondTop = 1;
  const secondWidth = 5;
  const secondHeight = 4;

  final sceneWidth = firstWidth + secondWidth;
  final sceneHeight = secondTop + secondHeight;
  final sceneImage = Image(width: sceneWidth, height: sceneHeight);

  _fillRegion(sceneImage, left: 0, top: 0, width: firstWidth, height: firstHeight, red: 255, green: 0, blue: 0);
  _fillRegion(
    sceneImage,
    left: secondLeft,
    top: secondTop,
    width: secondWidth,
    height: secondHeight,
    red: 0,
    green: 0,
    blue: 255,
  );

  return Uint8List.fromList(encodePng(sceneImage));
}

void _fillRegion(
  Image image, {
  required int left,
  required int top,
  required int width,
  required int height,
  required int red,
  required int green,
  required int blue,
}) {
  for (var y = top; y < top + height; y += 1) {
    for (var x = left; x < left + width; x += 1) {
      image.setPixelRgba(x, y, red, green, blue, 255);
    }
  }
}

/// Builds a regular 1x1 PNG that carries no golden scene metadata.
Uint8List _plainPngBytes() {
  final image = Image(width: 1, height: 1);
  image.setPixelRgba(0, 0, 0, 0, 0, 255);
  return Uint8List.fromList(encodePng(image));
}

List<num> _colorAt(Image image, int x, int y) {
  final pixel = image.getPixel(x, y);
  return [pixel.r, pixel.g, pixel.b];
}

/// Test-only helper to construct a legacy uncompressed PNG `iTXt` chunk before `IEND`.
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
        ..addByte(0) // null after keyword
        ..addByte(0) // uncompressed
        ..addByte(0) // compression method
        ..addByte(0) // empty languageTag
        ..addByte(0) // empty translatedKeyword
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
