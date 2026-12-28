import 'dart:ui' as ui;

import 'package:aniliberty_multiplatform/src/features/profile/widget/account_avatar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('avatar encoding keeps only the selected square', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..drawColor(const ui.Color(0xFFFF0000), ui.BlendMode.src)
      ..drawRect(
        const ui.Rect.fromLTWH(16, 0, 16, 16),
        ui.Paint()..color = const ui.Color(0xFF00FF00),
      );
    final picture = recorder.endRecording();
    addTearDown(picture.dispose);
    final image = await picture.toImage(32, 16);
    addTearDown(image.dispose);
    final crop = await encodeAccountAvatar(
      image,
      const ui.Rect.fromLTWH(16, 0, 16, 16),
    );
    final codec = await ui.instantiateImageCodec(crop);
    addTearDown(codec.dispose);
    final avatar = (await codec.getNextFrame()).image;
    addTearDown(avatar.dispose);
    expect(avatar.width, 16);
    expect(avatar.height, 16);
    final pixels = await avatar.toByteData();
    expect(pixels?.getUint32(0), 0x00FF00FF);
    expect(pixels?.getUint32(16 * 16 * 4 - 4), 0x00FF00FF);
  });
}
