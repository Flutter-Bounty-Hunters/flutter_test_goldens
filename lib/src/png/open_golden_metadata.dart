import 'dart:convert';
import 'dart:typed_data';

import 'package:open_golden/open_golden.dart';

/// The OpenGolden [Generator] identity for scenes produced by
/// `flutter_test_goldens`.
const openGoldenGenerator = Generator(
  name: 'flutter_test_goldens',
  framework: 'flutter',
);

/// Legacy PNG `iTXt` keyword written by versions of `flutter_test_goldens`
/// prior to adopting the OpenGolden protocol.
const legacyGoldenSceneMetadataKey = 'flutter_test_goldens';

/// Reads scene metadata from [pngBytes] as an [OpenGoldenDocument].
///
/// First attempts to read an `"opengolden"` `iTXt` chunk via [OpenGolden.read].
/// If [pngBytes] is a valid PNG without an `"opengolden"` chunk, falls back to
/// reading a legacy `"flutter_test_goldens"` `iTXt` chunk and translating it
/// into a [SceneType.golden] [OpenGoldenDocument].
///
/// Returns `null` if [pngBytes] carries neither OpenGolden nor legacy scene
/// metadata.
OpenGoldenDocument? readOpenGoldenOrLegacyScene(Uint8List pngBytes) {
  final document = OpenGolden.read(pngBytes);
  if (document != null) {
    return document;
  }

  final legacyJsonText = _readLegacyITXtChunk(pngBytes, legacyGoldenSceneMetadataKey);
  if (legacyJsonText == null) {
    return null;
  }

  final decoded = jsonDecode(legacyJsonText);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException(
      'Legacy "$legacyGoldenSceneMetadataKey" metadata chunk must contain a JSON object.',
    );
  }

  return parseLegacySceneMetadataToOpenGolden(decoded);
}

/// Embeds [document] into [pngBytes] using the OpenGolden protocol.
Uint8List writeOpenGoldenScene(
  Uint8List pngBytes,
  OpenGoldenDocument document, {
  bool compress = false,
}) {
  return OpenGolden.write(pngBytes, document, compress: compress);
}

/// Converts a legacy `"flutter_test_goldens"` JSON object into an
/// [OpenGoldenDocument] with [SceneType.golden].
///
/// Duplicate entry IDs (which could occur in pre-OpenGolden `Timeline` scenes)
/// are deterministically disambiguated via [deduplicateEntryId] so the
/// resulting document satisfies OpenGolden's unique-ID requirement.
OpenGoldenDocument parseLegacySceneMetadataToOpenGolden(Map<String, dynamic> json) {
  final description = json['description'] as String?;
  final rawImages = json['images'] as List<dynamic>;

  final usedIds = <String>{};
  final goldens = <ImageEntry>[];
  for (final rawImage in rawImages) {
    final image = rawImage as Map<String, dynamic>;
    final metadata = image['metadata'] as Map<String, dynamic>?;
    final topLeft = image['topLeft'] as Map<String, dynamic>;
    final size = image['size'] as Map<String, dynamic>;

    final rawId = image['id'] as String;
    final id = deduplicateEntryId(rawId, usedIds);
    final simulatedPlatform = metadata?['simulatedPlatform'] as String?;
    final imageDescription = metadata?['description'] as String?;

    goldens.add(
      ImageEntry(
        id: id,
        description: imageDescription,
        bounds: PixelRect(
          x: (topLeft['x'] as num).round(),
          y: (topLeft['y'] as num).round(),
          width: (size['width'] as num).round(),
          height: (size['height'] as num).round(),
        ),
        environment: simulatedPlatform != null && simulatedPlatform.isNotEmpty
            ? Environment(simulatedPlatform: simulatedPlatform.toLowerCase())
            : null,
      ),
    );
  }

  return OpenGoldenDocument(
    sceneType: SceneType.golden,
    description: description,
    goldens: goldens,
  );
}

/// Ensures [baseId] is unique within [usedIds], adding and returning it as-is
/// on first occurrence or appending `_2`, `_3`, ... on subsequent collisions.
String deduplicateEntryId(String baseId, Set<String> usedIds) {
  if (usedIds.add(baseId)) {
    return baseId;
  }

  var suffix = 2;
  while (true) {
    final candidate = '${baseId}_$suffix';
    if (usedIds.add(candidate)) {
      return candidate;
    }
    suffix += 1;
  }
}

/// Reads the PNG canvas dimensions (`IHDR` width and height) from [pngBytes].
///
/// Assumes [pngBytes] has already been validated as a PNG container.
PixelSize readPngCanvasSize(Uint8List pngBytes) {
  if (pngBytes.length < 24) {
    throw const FormatException('PNG buffer too short to contain IHDR.');
  }
  final view = ByteData.sublistView(pngBytes, 16, 24);
  return PixelSize(
    width: view.getUint32(0),
    height: view.getUint32(4),
  );
}

/// Minimal read-only scanner for legacy uncompressed `iTXt` chunks matching
/// [targetKeyword] in a validated PNG buffer.
///
/// Non-matching `iTXt` chunks and all other chunk types are ignored.
String? _readLegacyITXtChunk(Uint8List pngBytes, String targetKeyword) {
  final keywordBytes = ascii.encode(targetKeyword);
  var offset = 8; // Skip validated 8-byte PNG signature.

  while (offset + 12 <= pngBytes.length) {
    final dataLength = ByteData.sublistView(pngBytes, offset, offset + 4).getUint32(0);
    final dataStart = offset + 8;
    final dataEnd = dataStart + dataLength;
    if (dataEnd + 4 > pngBytes.length) {
      break;
    }

    // Match chunk type 'iTXt' (0x69, 0x54, 0x58, 0x74).
    final isITXt = pngBytes[offset + 4] == 0x69 &&
        pngBytes[offset + 5] == 0x54 &&
        pngBytes[offset + 6] == 0x58 &&
        pngBytes[offset + 7] == 0x74;

    offset = dataEnd + 4; // Advance past CRC.

    if (!isITXt) {
      continue;
    }

    final keywordEnd = _indexOfZero(pngBytes, dataStart, dataEnd);
    if (keywordEnd == -1 || !_matchesBytes(pngBytes, dataStart, keywordEnd, keywordBytes)) {
      continue;
    }

    // After keyword + null separator: compressionFlag (1) + compressionMethod (1).
    final flagOffset = keywordEnd + 1;
    if (flagOffset + 2 > dataEnd) {
      throw FormatException('Malformed legacy "$targetKeyword" iTXt chunk.');
    }

    final compressionFlag = pngBytes[flagOffset];
    if (compressionFlag != 0) {
      throw FormatException(
        'Legacy "$targetKeyword" iTXt chunk is compressed, which is not supported.',
      );
    }

    // Skip languageTag (null-terminated) and translatedKeyword (null-terminated).
    final langEnd = _indexOfZero(pngBytes, flagOffset + 2, dataEnd);
    if (langEnd == -1) {
      throw FormatException('Malformed legacy "$targetKeyword" iTXt chunk.');
    }
    final translatedEnd = _indexOfZero(pngBytes, langEnd + 1, dataEnd);
    if (translatedEnd == -1) {
      throw FormatException('Malformed legacy "$targetKeyword" iTXt chunk.');
    }

    final textStart = translatedEnd + 1;
    return utf8.decode(Uint8List.sublistView(pngBytes, textStart, dataEnd));
  }

  return null;
}

int _indexOfZero(Uint8List bytes, int start, int end) {
  for (var i = start; i < end; i += 1) {
    if (bytes[i] == 0) {
      return i;
    }
  }
  return -1;
}

bool _matchesBytes(Uint8List bytes, int start, int end, List<int> expected) {
  if (end - start != expected.length) {
    return false;
  }
  for (var i = 0; i < expected.length; i += 1) {
    if (bytes[start + i] != expected[i]) {
      return false;
    }
  }
  return true;
}
