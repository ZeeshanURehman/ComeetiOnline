import 'dart:convert';
import 'dart:typed_data';

import 'package:comeeti_online/core/images/photo_processing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Sharp grey checkerboard (no near-white pixels).
img.Image checkerboard(int w, int h, {int square = 6}) {
  final image = img.Image(width: w, height: h);
  for (final p in image) {
    final dark = ((p.x ~/ square) + (p.y ~/ square)).isEven;
    final v = dark ? 60 : 180;
    p
      ..r = v
      ..g = v
      ..b = v;
  }
  return image;
}

/// A JPEG as a phone camera writes it: with camera make and GPS in EXIF.
Uint8List cameraJpeg(img.Image image, {int? orientation}) {
  image.exif.imageIfd['Make'] = img.IfdValueAscii('SecretPhoneMaker');
  image.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
  if (orientation != null) image.exif.imageIfd.orientation = orientation;
  return img.encodeJpg(image, quality: 92);
}

bool hasExifSegment(Uint8List jpeg) {
  // APP1 marker followed by "Exif".
  for (var i = 0; i + 9 < jpeg.length; i++) {
    if (jpeg[i] == 0xFF &&
        jpeg[i + 1] == 0xE1 &&
        latin1.decode(jpeg.sublist(i + 4, i + 8)) == 'Exif') {
      return true;
    }
  }
  return false;
}

void main() {
  test('fixture really carries EXIF before processing', () {
    final raw = cameraJpeg(checkerboard(1600, 1000));
    expect(hasExifSegment(raw), isTrue);
    expect(
      latin1.decode(raw, allowInvalid: true),
      contains('SecretPhoneMaker'),
    );
  });

  test('CNIC photos lose all EXIF, including camera make and GPS', () {
    final out = processCnicPhoto(cameraJpeg(checkerboard(1600, 1000)));
    expect(hasExifSegment(out.bytes), isFalse);
    expect(
      latin1.decode(out.bytes, allowInvalid: true),
      isNot(contains('SecretPhoneMaker')),
    );
    expect(img.decodeJpg(out.bytes)!.exif.isEmpty, isTrue);
  });

  test('the camera rotation is applied before EXIF is removed', () {
    // Orientation 6 = rotate 90 degrees clockwise to display upright.
    final out = processCnicPhoto(
      cameraJpeg(checkerboard(1600, 1000), orientation: 6),
    );
    expect((out.width, out.height), (1000, 1600));
  });

  test('a sharp, well-lit card has no issues', () {
    final out = processCnicPhoto(cameraJpeg(checkerboard(1600, 1000)));
    expect(out.issues, isEmpty);
  });

  test('a blurry photo is flagged', () {
    final smooth = img.Image(width: 1600, height: 1000);
    for (final p in smooth) {
      final v = 40 + (p.x * 150 ~/ 1600);
      p
        ..r = v
        ..g = v
        ..b = v;
    }
    expect(
      processCnicPhoto(cameraJpeg(smooth)).issues,
      contains(PhotoIssue.blurry),
    );
  });

  test('glare is flagged', () {
    final image = checkerboard(1600, 1000);
    img.fillRect(
      image,
      x1: 300,
      y1: 200,
      x2: 1000,
      y2: 700,
      color: img.ColorRgb8(255, 255, 255),
    );
    expect(
      processCnicPhoto(cameraJpeg(image)).issues,
      contains(PhotoIssue.glare),
    );
  });

  test('a photo too small to read is flagged', () {
    expect(
      processCnicPhoto(cameraJpeg(checkerboard(600, 380))).issues,
      contains(PhotoIssue.tooSmall),
    );
  });

  test('large photos are reduced to 2000 px on the long side', () {
    final out = processCnicPhoto(cameraJpeg(checkerboard(3000, 1900)));
    expect(out.width, 2000);
    expect(out.height, closeTo(1267, 1));
  });

  test('profile pictures become 512 px squares without EXIF', () {
    final out = processAvatarPhoto(cameraJpeg(checkerboard(1200, 900)));
    final decoded = img.decodeJpg(out.bytes)!;
    expect((decoded.width, decoded.height), (512, 512));
    expect(hasExifSegment(out.bytes), isFalse);
  });

  test('files that are not images are rejected', () {
    expect(
      () => processCnicPhoto(Uint8List.fromList(utf8.encode('not an image'))),
      throwsA(isA<PhotoProcessingException>()),
    );
  });
}
