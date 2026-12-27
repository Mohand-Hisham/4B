import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

enum PhotoFailure implements Exception { camera, unreadable }

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => const DevicePhotoPicker(),
);

abstract interface class PhotoPicker {
  /// Returns a JPEG that is ready to send, or null when the person cancels.
  /// Throws a [PhotoFailure].
  Future<Uint8List?> pick({required bool fromCamera});

  /// Deletes a photo from an earlier run that the system closed too soon.
  Future<void> discardLost();
}

/// The longest side after resizing. Small print on a card stays readable.
const _maxSide = 2000;

/// Uses the camera app and the photo library of the phone.
///
/// A photo is drawn again before it is used. That turns it upright, makes it
/// smaller, and leaves out what the camera wrote in the file, such as the place.
class DevicePhotoPicker implements PhotoPicker {
  const DevicePhotoPicker();

  @override
  Future<Uint8List?> pick({required bool fromCamera}) async {
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        requestFullMetadata: false,
      );
    } on PlatformException {
      throw fromCamera ? PhotoFailure.camera : PhotoFailure.unreadable;
    }
    if (file == null) return null;
    try {
      return await _redraw(await file.readAsBytes());
    } on Exception {
      throw PhotoFailure.unreadable;
    } finally {
      await _delete(file);
    }
  }

  @override
  Future<void> discardLost() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final lost = await ImagePicker().retrieveLostData();
      for (final file in lost.files ?? const <XFile>[]) {
        await _delete(file);
      }
    } on PlatformException {
      return;
    }
  }

  /// The plugin hands over a copy, so the person's own photo stays.
  static Future<void> _delete(XFile file) async {
    try {
      await File(file.path).delete();
    } on FileSystemException {
      return;
    }
  }

  static Future<Uint8List> _redraw(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        final scale = min(1, _maxSide / max(width, height));
        return ui.TargetImageSize(
          width: max(1, (width * scale).round()),
          height: max(1, (height * scale).round()),
        );
      },
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final pixels = await image.toByteData();
        return await compute(_encode, (image.width, image.height, pixels!));
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  static Uint8List _encode((int, int, ByteData) photo) => img.encodeJpg(
    img.Image.fromBytes(
      width: photo.$1,
      height: photo.$2,
      bytes: photo.$3.buffer,
      bytesOffset: photo.$3.offsetInBytes,
      numChannels: 4,
    ),
    quality: 85,
  );
}
