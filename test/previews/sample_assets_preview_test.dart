@Tags(['preview'])
library;

import 'dart:io';

import 'package:comeeti_online/features/registration/sample_avatar.dart';
import 'package:comeeti_online/features/registration/sample_cnic.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Writes the demonstration sample images exactly as the app generates
/// them, and checks they are what they claim to be.
void main() {
  test('sample CNIC cards and sample avatar', () {
    Directory('build/previews').createSync(recursive: true);
    for (final front in [true, false]) {
      final bytes = SampleCnic.drawCard(front: front);
      final card = img.decodeJpg(bytes)!;
      expect((card.width, card.height), (1600, 1010));
      File(
        'build/previews/sample_cnic_${front ? 'front' : 'back'}.jpg',
      ).writeAsBytesSync(bytes);
    }
    final avatar = sampleAvatarJpeg();
    expect(img.decodeJpg(avatar)!.width, 512);
    File('build/previews/sample_avatar.jpg').writeAsBytesSync(avatar);
  });
}
