import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'profile_image_service.dart';

Uint8List compressProfileImage(
  Uint8List input, {
  int maxBytes = profileImageMaxSizeBytes,
  int maxDimension = 512,
}) {
  final decoded = img.decodeImage(input);
  if (decoded == null) {
    throw const FormatException('The selected file is not a supported image.');
  }

  final oriented = img.bakeOrientation(decoded);
  var dimension = math.min(
    maxDimension,
    math.max(oriented.width, oriented.height),
  );
  const qualities = [85, 75, 65, 55, 45, 35, 25, 15];

  while (dimension >= 32) {
    final resized = _resizeToFit(oriented, dimension);
    for (final quality in qualities) {
      final encoded = Uint8List.fromList(
        img.encodeJpg(resized, quality: quality),
      );
      if (encoded.length <= maxBytes) return encoded;
    }
    dimension = (dimension * 0.8).floor();
  }

  throw const FormatException(
    'The selected image could not be compressed below 200 KB.',
  );
}

img.Image _resizeToFit(img.Image source, int maxDimension) {
  final largestSide = math.max(source.width, source.height);
  if (largestSide <= maxDimension) return source;
  final scale = maxDimension / largestSide;
  return img.copyResize(
    source,
    width: math.max(1, (source.width * scale).round()),
    height: math.max(1, (source.height * scale).round()),
  );
}
