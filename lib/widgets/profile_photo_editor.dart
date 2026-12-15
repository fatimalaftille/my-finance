import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/profile_image_compressor.dart';
import '../services/profile_image_service.dart';

typedef ProfileImagePicker = Future<Uint8List?> Function();

class ProfileImageSelection {
  const ProfileImageSelection({required this.bytes});

  final Uint8List bytes;
}

class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    required this.userId,
    required this.initials,
    required this.imageUrl,
    required this.service,
    this.radius = 34,
    super.key,
  });

  final String userId;
  final String initials;
  final String? imageUrl;
  final ProfileImageService service;
  final double radius;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  late String? _currentImageUrl;
  late StreamSubscription<String?> _imageSubscription;
  Future<Uint8List?>? _imageFuture;

  @override
  void initState() {
    super.initState();
    _currentImageUrl = widget.imageUrl;
    _listenForImageChanges();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant ProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.service != widget.service) {
      _imageSubscription.cancel();
      _currentImageUrl = widget.imageUrl;
      _listenForImageChanges();
      _loadImage();
    }
  }

  void _listenForImageChanges() {
    _imageSubscription = widget.service
        .watchProfileImage(widget.userId)
        .listen(
          (imageUrl) {
            if (!mounted) return;
            if (_currentImageUrl == imageUrl) return;
            setState(() {
              _currentImageUrl = imageUrl;
              _loadImage();
            });
          },
          onError: (Object error, StackTrace stackTrace) {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: error,
                stack: stackTrace,
                library: 'profile image',
                context: ErrorDescription(
                  'while watching the profile image URL',
                ),
              ),
            );
          },
        );
  }

  void _loadImage() {
    final imageUrl = _currentImageUrl;
    _imageFuture = imageUrl == null
        ? Future<Uint8List?>.value()
        : widget.service.loadProfileImage(imageUrl);
  }

  @override
  void dispose() {
    _imageSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = _currentImageUrl;
    if (imageUrl == null) return _fallback(context);
    return FutureBuilder<Uint8List?>(
      future: _imageFuture,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || snapshot.hasError) return _fallback(context);
        return CircleAvatar(
          key: const ValueKey('profile-image-avatar'),
          radius: widget.radius,
          backgroundImage: MemoryImage(bytes),
        );
      },
    );
  }

  Widget _fallback(BuildContext context) => CircleAvatar(
    radius: widget.radius,
    backgroundColor: Theme.of(context).colorScheme.primary,
    foregroundColor: Theme.of(context).colorScheme.onPrimary,
    child: Text(
      widget.initials,
      style: TextStyle(
        fontSize: widget.radius * 0.65,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class ProfilePhotoEditor extends StatefulWidget {
  const ProfilePhotoEditor({
    required this.userId,
    required this.initials,
    required this.imageUrl,
    required this.service,
    this.picker,
    super.key,
  });

  final String userId;
  final String initials;
  final String? imageUrl;
  final ProfileImageService service;
  final ProfileImagePicker? picker;

  @override
  State<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends State<ProfilePhotoEditor> {
  ProfileImageSelection? _selection;
  bool _saving = false;
  bool _removing = false;
  String? _error;
  String? _message;

  Future<Uint8List?> _pickFromGallery() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
    );
    return file?.readAsBytes();
  }

  Future<void> _selectImage() async {
    setState(() {
      _error = null;
      _message = null;
    });
    try {
      final selection = await (widget.picker ?? _pickFromGallery)();
      if (!mounted || selection == null) return;
      final compressedBytes = compressProfileImage(selection);
      setState(
        () => _selection = ProfileImageSelection(bytes: compressedBytes),
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Could not process that image. Choose a valid picture and try again.',
        );
      }
    }
  }

  Future<void> _saveImage() async {
    final selection = _selection;
    if (selection == null) return;
    setState(() {
      _saving = true;
      _error = null;
      _message = null;
    });
    try {
      await widget.service.saveProfileImage(widget.userId, selection.bytes);
      if (mounted) {
        setState(() {
          _selection = null;
          _message = 'Profile picture saved.';
        });
      }
    } on ProfileImageDocumentTooLargeException {
      if (mounted) {
        setState(
          () => _error = 'Your profile data is too large to save this picture. Remove some profile data or choose another image.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Could not save the profile picture. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _removeImage() async {
    if (_selection != null && widget.imageUrl == null) {
      setState(() {
        _selection = null;
        _message = null;
      });
      return;
    }
    setState(() {
      _removing = true;
      _error = null;
      _message = null;
    });
    try {
      await widget.service.removeProfileImage(widget.userId);
      if (mounted) {
        setState(() {
          _selection = null;
          _message = 'Profile picture removed.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error =
              'Could not remove the profile picture. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selection = _selection;
    return Column(
      children: [
        selection == null
            ? ProfileAvatar(
                userId: widget.userId,
                initials: widget.initials,
                imageUrl: widget.imageUrl,
                service: widget.service,
              )
            : CircleAvatar(
                key: const ValueKey('profile-image-preview'),
                radius: 34,
                backgroundImage: MemoryImage(selection.bytes),
              ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _saving || _removing ? null : _selectImage,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                widget.imageUrl == null ? 'Choose picture' : 'Change picture',
              ),
            ),
            if (selection != null)
              FilledButton.icon(
                onPressed: _saving || _removing ? null : _saveImage,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: const Text('Save picture'),
              ),
            if (widget.imageUrl != null ||
                (selection != null && widget.imageUrl == null))
              TextButton.icon(
                onPressed: _saving || _removing ? null : _removeImage,
                icon: _removing
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline),
                label: Text(
                  widget.imageUrl == null
                      ? 'Discard preview'
                      : 'Remove picture',
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'JPEG image · up to 200 KB',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(
            _message!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ],
      ],
    );
  }
}
