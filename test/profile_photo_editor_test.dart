import 'dart:async';

import 'package:expense_tracker/services/profile_image_service.dart';
import 'package:expense_tracker/theme/appearance.dart';
import 'package:expense_tracker/widgets/profile_photo_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryProfileImageService implements ProfileImageService {
  final _updates = StreamController<String?>.broadcast(sync: true);
  String? imageDataUrl;
  Uint8List? imageBytes;
  Object? saveError;
  Object? removeError;
  int saveCalls = 0;
  int removeCalls = 0;

  @override
  Stream<String?> watchProfileImage(String userId) =>
      Stream<String?>.multi((controller) {
        controller.add(imageDataUrl);
        final subscription = _updates.stream.listen(controller.add);
        controller.onCancel = subscription.cancel;
      });

  @override
  Future<Uint8List?> loadProfileImage(String imageDataUrl) async =>
      imageDataUrl == this.imageDataUrl
      ? decodeProfileImageDataUrl(imageDataUrl)
      : null;

  @override
  Future<void> saveProfileImage(String userId, Uint8List bytes) async {
    saveCalls++;
    if (saveError case final error?) throw error;
    imageBytes = bytes;
    imageDataUrl = profileImageDataUrl(bytes);
    _updates.add(imageDataUrl);
  }

  @override
  Future<void> removeProfileImage(String userId) async {
    removeCalls++;
    if (removeError case final error?) throw error;
    imageBytes = null;
    imageDataUrl = null;
    _updates.add(null);
  }

  Future<void> dispose() => _updates.close();
}

void main() {
  testWidgets('profile picture previews, saves, replaces and is removed', (
    tester,
  ) async {
    final service = _MemoryProfileImageService();
    addTearDown(service.dispose);
    final imageBytes = (await rootBundle.load(
      'assets/images/my_finance_logo.png',
    )).buffer.asUint8List();

    Widget editor({String? imageUrl}) => MaterialApp(
      theme: buildFinanceTheme(AccentTheme.emerald, Brightness.dark),
      home: Scaffold(
        body: Center(
          child: ProfilePhotoEditor(
            userId: 'profile-test-user',
            initials: 'PT',
            imageUrl: imageUrl,
            service: service,
            picker: () async => imageBytes,
          ),
        ),
      ),
    );

    await tester.pumpWidget(editor());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose picture'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('profile-image-preview')), findsOneWidget);
    expect(find.text('Save picture'), findsOneWidget);
    expect(service.saveCalls, 0);

    await tester.tap(find.text('Save picture'));
    await tester.pumpAndSettle();

    expect(service.saveCalls, 1);
    expect(service.imageBytes, isNot(imageBytes));
    expect(service.imageBytes!.length, lessThanOrEqualTo(200 * 1024));
    expect(find.text('Profile picture saved.'), findsOneWidget);
    expect(
      decodeProfileImageDataUrl(service.imageDataUrl!)!.length,
      service.imageBytes!.length,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-image-avatar')), findsOneWidget);

    await tester.pumpWidget(editor(imageUrl: service.imageDataUrl));
    await tester.pumpAndSettle();
    expect(find.text('Change picture'), findsOneWidget);
    expect(find.text('Remove picture'), findsOneWidget);

    await tester.tap(find.text('Change picture'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-image-preview')), findsOneWidget);
    await tester.tap(find.text('Save picture'));
    await tester.pumpAndSettle();
    expect(service.saveCalls, 2);

    await tester.pumpWidget(editor(imageUrl: service.imageDataUrl));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove picture'));
    await tester.pumpAndSettle();

    expect(service.removeCalls, 1);
    expect(service.imageDataUrl, isNull);
    expect(find.text('Profile picture removed.'), findsOneWidget);
  });

  testWidgets('invalid image is rejected before preview or save', (
    tester,
  ) async {
    final service = _MemoryProfileImageService();
    addTearDown(service.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFinanceTheme(AccentTheme.emerald, Brightness.dark),
        home: Scaffold(
          body: ProfilePhotoEditor(
            userId: 'profile-test-user',
            initials: 'PT',
            imageUrl: null,
            service: service,
            picker: () async => Uint8List.fromList([0, 1, 2]),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Choose picture'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not process that image'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-image-preview')), findsNothing);
    expect(service.saveCalls, 0);
  });

  testWidgets('Firestore size and write errors are reported safely', (
    tester,
  ) async {
    final service = _MemoryProfileImageService()
      ..saveError = const ProfileImageDocumentTooLargeException();
    addTearDown(service.dispose);
    final imageBytes = (await rootBundle.load(
      'assets/images/my_finance_logo.png',
    )).buffer.asUint8List();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFinanceTheme(AccentTheme.emerald, Brightness.dark),
        home: Scaffold(
          body: ProfilePhotoEditor(
            userId: 'profile-test-user',
            initials: 'PT',
            imageUrl: null,
            service: service,
            picker: () async => imageBytes,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Choose picture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save picture'));
    await tester.pumpAndSettle();

    expect(find.textContaining('profile data is too large'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-image-preview')), findsOneWidget);
    expect(service.imageDataUrl, isNull);
  });

  testWidgets('Firestore removal errors are reported without losing image', (
    tester,
  ) async {
    final service = _MemoryProfileImageService()
      ..removeError = StateError('offline');
    addTearDown(service.dispose);
    final bytes = (await rootBundle.load('assets/images/my_finance_logo.png'))
        .buffer
        .asUint8List();
    final existingDataUrl = profileImageDataUrl(bytes);
    service
      ..imageDataUrl = existingDataUrl
      ..imageBytes = bytes;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFinanceTheme(AccentTheme.emerald, Brightness.dark),
        home: Scaffold(
          body: ProfilePhotoEditor(
            userId: 'profile-test-user',
            initials: 'PT',
            imageUrl: existingDataUrl,
            service: service,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove picture'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Could not remove the profile picture'),
      findsOneWidget,
    );
    expect(service.imageDataUrl, existingDataUrl);
  });
}
