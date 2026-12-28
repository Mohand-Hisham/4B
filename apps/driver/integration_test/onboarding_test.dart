// Runs on an Android device against the local stack: a new driver fills in the whole
// application, sends real photos to Storage, and applies. Then staff can review it in the
// admin site. The photos come from this file instead of the camera.
// Needs `pnpm db:start`, `adb reverse tcp:54321 tcp:54321` and
// --dart-define-from-file=../../.env.dev.json.
import 'dart:io';
import 'dart:math';

import 'package:driver/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_data/fourb_data.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Photos extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    final photo = img.Image(width: 2400, height: 1500);
    img.fill(photo, color: img.ColorRgb8(90, 120, 200));
    final file = File(
      '${Directory.systemTemp.path}/${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await file.writeAsBytes(img.encodeJpg(photo));
    return XFile(file.path);
  }

  @override
  Future<LostDataResponse> getLostData() async => LostDataResponse.empty();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// The network is real, so wait for the screen instead of a fixed time.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 500));
        return;
      }
    }
    fail('Did not appear: $finder');
  }

  /// The keyboard and page changes still move things, so tap only once the
  /// target can be reached.
  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 50; i++) {
      await tester.ensureVisible(finder);
      await tester.pump(const Duration(milliseconds: 300));
      if (finder.hitTestable().evaluate().isNotEmpty) {
        await tester.tap(finder);
        return;
      }
    }
    fail('Could not be tapped: $finder');
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await waitFor(tester, find.text(text));
    await tapOn(tester, find.text(text).last);
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> type(WidgetTester tester, String label, String value) async {
    final field = find.descendant(
      of: find.widgetWithText(FourBTextField, label),
      matching: find.byType(TextField),
    );
    await waitFor(tester, field);
    await tester.ensureVisible(field);
    await tester.enterText(field, value);
    await tester.pump();
  }

  testWidgets('a new driver applies', (tester) async {
    ImagePickerPlatform.instance = _Photos();
    await SharedPreferencesAsync().clear();
    await const SecureSessionStorage().removePersistedSession();
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await app.main();

    await tap(tester, 'Continue in English');
    final number = Random().nextInt(100000).toString().padLeft(5, '0');
    await waitFor(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), '010000$number');
    await tap(tester, 'Send code');
    await waitFor(tester, find.text('Enter the code'));
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    await tap(tester, 'Continue');
    await waitFor(tester, find.text('Tell us about you'));
    await tester.enterText(find.byType(TextField), 'Test Driver');
    await tapOn(tester, find.byType(Checkbox));
    await tap(tester, 'Start');

    await waitFor(tester, find.text('Three steps to your first trip'));
    await tap(tester, 'Continue');
    await type(tester, 'Full name, as on your ID', 'Test Driver $number');
    await tap(tester, 'Choose a date');
    await tap(tester, 'OK');
    await tap(tester, 'Choose your area');
    await tap(tester, 'Dokki');
    await tap(tester, 'Save and continue');

    await type(tester, 'Make and model', 'Toyota Corolla');
    await type(tester, 'Year', '2019');
    await type(tester, 'Colour', 'White');
    await type(tester, 'Plate', 'س ن ق ${1 + Random().nextInt(9999)}');
    await tap(tester, 'Save and continue');

    for (final (name, boxes, date) in [
      ('National ID', ['Front side', 'Back side'], true),
      ('Driving licence', ['Front side', 'Back side'], true),
      ('Vehicle licence', ['Front side', 'Back side'], true),
      ('Criminal record', ['Photo of the certificate'], true),
      ('Your photo', ['Take a photo or choose one'], false),
    ]) {
      await waitFor(tester, find.text('Send for review'));
      await tap(tester, name);
      for (final (index, box) in boxes.indexed) {
        await tap(tester, box);
        await tap(tester, 'Take a photo');
        final added = find.text('Tap to change it');
        for (var i = 0; i < 100 && added.evaluate().length <= index; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(added, findsNWidgets(index + 1));
      }
      if (date) {
        await tap(tester, 'Choose a date');
        await tap(tester, 'OK');
      }
      await tap(tester, 'Save document');
    }
    await waitFor(tester, find.text('Send for review'));
    await tap(tester, 'Send for review');
    await waitFor(tester, find.text("We're checking your documents"));
    await tap(tester, 'See my documents');
    await waitFor(tester, find.text('In review'));
    expect(find.text('In review'), findsNWidgets(5));
  });
}
