import 'dart:typed_data';

import 'package:expense_tracker/services/profile_image_compressor.dart';
import 'package:expense_tracker/services/profile_image_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('compresses and resizes images to the 200 KB limit', () {
    final source = img.Image(width: 1200, height: 900);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgb(x, y, x % 256, y % 256, (x + y) % 256);
      }
    }

    final compressed = compressProfileImage(
      Uint8List.fromList(img.encodePng(source)),
    );
    final decoded = img.decodeImage(compressed)!;

    expect(compressed.length, lessThanOrEqualTo(profileImageMaxSizeBytes));
    expect(decoded.width, lessThanOrEqualTo(512));
    expect(decoded.height, lessThanOrEqualTo(512));
  });

  test('rejects invalid images', () {
    expect(
      () => compressProfileImage(Uint8List.fromList([0, 1, 2, 3])),
      throwsA(isA<FormatException>()),
    );
  });

  test('encodes and decodes the Firestore data URL format', () {
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final dataUrl = profileImageDataUrl(bytes);

    expect(dataUrl, startsWith('data:image/jpeg;base64,'));
    expect(decodeProfileImageDataUrl(dataUrl), bytes);
    expect(decodeProfileImageDataUrl('https://example.test/image.jpg'), isNull);
    expect(
      decodeProfileImageDataUrl('data:image/jpeg;base64,invalid***'),
      isNull,
    );
  });

  test('checks the complete profile size including existing fields', () {
    expect(
      isFirestoreDocumentWithinSafeLimit({
        'name': 'Finance User',
        'preferences': {'theme': 'royalBlue'},
        'profileImageUrl': profileImageDataUrl(Uint8List(128)),
      }, documentPath: 'users/user-1'),
      isTrue,
    );

    expect(
      isFirestoreDocumentWithinSafeLimit({
        'existingLargeField': List<String>.filled(1024 * 1024, 'x').join(),
        'profileImageUrl': profileImageDataUrl(Uint8List(128)),
      }, documentPath: 'users/user-1'),
      isFalse,
    );
  });
}
