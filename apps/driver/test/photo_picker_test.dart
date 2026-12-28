import 'dart:io';

import 'package:driver/features/onboarding/application/photo_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

class _Platform extends ImagePickerPlatform {
  Object? answer;
  LostDataResponse lost = LostDataResponse.empty();

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    if (answer case final PlatformException error) throw error;
    return answer as XFile?;
  }

  @override
  Future<LostDataResponse> getLostData() async => lost;
}

/// A photo as a phone writes it: turned on its side, with a place in it.
Uint8List cameraPhoto(int width, int height) {
  final photo = img.Image(width: width, height: height);
  img.fill(photo, color: img.ColorRgb8(20, 160, 60));
  photo.exif.imageIfd.orientation = 6;
  photo.exif.imageIfd['Make'] = 'SecretPhoneMaker';
  photo.exif.gpsIfd.data[1] = img.IfdValueAscii('SecretPlace');
  return img.encodeJpg(photo, quality: 80);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Platform platform;
  late Directory folder;

  setUp(() {
    ImagePickerPlatform.instance = platform = _Platform();
    folder = Directory.systemTemp.createTempSync('photo_picker_test');
  });
  tearDown(() => folder.deleteSync(recursive: true));

  XFile file(List<int> bytes) =>
      XFile((File('${folder.path}/photo.jpg')..writeAsBytesSync(bytes)).path);

  const picker = DevicePhotoPicker();

  testWidgets('makes a smaller upright JPEG without the camera data', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final original = cameraPhoto(3000, 1000);
      expect(String.fromCharCodes(original), contains('SecretPlace'));
      platform.answer = file(original);
      final photo = (await picker.pick(fromCamera: true))!;

      final text = String.fromCharCodes(photo);
      expect(text, isNot(contains('Secret')));
      expect(text, isNot(contains('Exif')));
      final decoded = img.decodeJpg(photo)!;
      expect(decoded.exif.isEmpty, isTrue);
      expect(decoded.height, 2000);
      expect(decoded.width, closeTo(667, 1));
      final pixel = decoded.getPixel(300, 1000);
      expect(pixel.g, greaterThan(pixel.r + 80));
      // The copy on the phone is gone.
      expect(folder.listSync(), isEmpty);
    });
  });

  testWidgets('keeps a small photo at its size', (tester) async {
    await tester.runAsync(() async {
      platform.answer = file(img.encodePng(img.Image(width: 300, height: 200)));
      final photo = img.decodeJpg((await picker.pick(fromCamera: false))!)!;
      expect((photo.width, photo.height), (300, 200));
    });
  });

  testWidgets('explains what went wrong', (tester) async {
    await tester.runAsync(() async {
      expect(await picker.pick(fromCamera: true), isNull);
      platform.answer = PlatformException(code: 'no_available_camera');
      await expectLater(
        picker.pick(fromCamera: true),
        throwsA(PhotoFailure.camera),
      );
      platform.answer = file([1, 2, 3]);
      await expectLater(
        picker.pick(fromCamera: false),
        throwsA(PhotoFailure.unreadable),
      );
      expect(folder.listSync(), isEmpty);
    });
  });

  testWidgets('removes a photo that a closed app left behind', (tester) async {
    await tester.runAsync(() async {
      final left = file([1]);
      platform.lost = LostDataResponse(file: left, files: [left]);
      await picker.discardLost();
      expect(folder.listSync(), isEmpty);
    });
  });
}
