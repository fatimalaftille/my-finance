import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../firebase.dart';

const profileImageMaxSizeBytes = 200 * 1024;
const firestoreDocumentMaxSizeBytes = 1024 * 1024;
const firestoreDocumentSafetyMarginBytes = 16 * 1024;

abstract interface class ProfileImageService {
  Stream<String?> watchProfileImage(String userId);

  Future<Uint8List?> loadProfileImage(String imageDataUrl);

  Future<void> saveProfileImage(String userId, Uint8List bytes);

  Future<void> removeProfileImage(String userId);
}

class FirebaseProfileImageService implements ProfileImageService {
  FirebaseProfileImageService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseServices.firestore;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _profile(String userId) =>
      _firestore.collection('users').doc(userId);

  @override
  Stream<String?> watchProfileImage(String userId) =>
      _profile(userId).snapshots().map((snapshot) {
        final value = snapshot.data()?['profileImageUrl'];
        return value is String && value.isNotEmpty ? value : null;
      });

  @override
  Future<Uint8List?> loadProfileImage(String imageDataUrl) async {
    return decodeProfileImageDataUrl(imageDataUrl);
  }

  @override
  Future<void> saveProfileImage(String userId, Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > profileImageMaxSizeBytes) {
      throw ArgumentError.value(bytes.length, 'bytes', 'Invalid image size.');
    }

    final imageDataUrl = profileImageDataUrl(bytes);
    final profile = _profile(userId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(profile);
      final resultingData =
          Map<String, dynamic>.from(
              snapshot.data() ?? const <String, dynamic>{},
            )
            ..['profileImageUrl'] = imageDataUrl
            ..['updatedAt'] = Timestamp.now();
      if (!isFirestoreDocumentWithinSafeLimit(
        resultingData,
        documentPath: profile.path,
      )) {
        throw const ProfileImageDocumentTooLargeException();
      }

      transaction.set(profile, {
        'profileImageUrl': imageDataUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  @override
  Future<void> removeProfileImage(String userId) async {
    await _profile(userId).set({
      'profileImageUrl': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

class ProfileImageDocumentTooLargeException implements Exception {
  const ProfileImageDocumentTooLargeException();

  @override
  String toString() => 'The profile document is too large for this image.';
}

const _profileImagePrefix = 'data:image/jpeg;base64,';

String profileImageDataUrl(Uint8List bytes) =>
    '$_profileImagePrefix${base64Encode(bytes)}';

Uint8List? decodeProfileImageDataUrl(String imageDataUrl) {
  if (!imageDataUrl.startsWith(_profileImagePrefix)) return null;
  try {
    return Uint8List.fromList(
      base64Decode(imageDataUrl.substring(_profileImagePrefix.length)),
    );
  } on FormatException {
    return null;
  }
}

int estimateFirestoreDocumentSize(
  Map<String, dynamic> data, {
  String documentPath = '',
}) {
  var size = 32 + _utf8Length(documentPath) + 1;
  for (final entry in data.entries) {
    size += _utf8Length(entry.key) + 1 + _firestoreValueSize(entry.value);
  }
  return size;
}

bool isFirestoreDocumentWithinSafeLimit(
  Map<String, dynamic> data, {
  String documentPath = '',
}) =>
    estimateFirestoreDocumentSize(data, documentPath: documentPath) <=
    firestoreDocumentMaxSizeBytes - firestoreDocumentSafetyMarginBytes;

int _firestoreValueSize(Object? value) {
  if (value == null || value is bool) return 1;
  if (value is int || value is double) return 8;
  if (value is String) return _utf8Length(value) + 1;
  if (value is Timestamp || value is DateTime) return 8;
  if (value is GeoPoint) return 16;
  if (value is Blob) return value.bytes.length + 1;
  if (value is DocumentReference) return _utf8Length(value.path) + 1;
  if (value is List) {
    return 1 +
        value.fold<int>(0, (size, item) => size + _firestoreValueSize(item));
  }
  if (value is Map) {
    var size = 1;
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw const FormatException('Profile data contains a non-string key.');
      }
      size +=
          _utf8Length(entry.key as String) +
          1 +
          _firestoreValueSize(entry.value);
    }
    return size;
  }
  throw FormatException(
    'Profile data contains an unsupported Firestore value: '
    '${value.runtimeType}.',
  );
}

int _utf8Length(String value) => utf8.encode(value).length;
