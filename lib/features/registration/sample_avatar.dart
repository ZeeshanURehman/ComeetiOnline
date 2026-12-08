import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A fictional profile picture for demonstration builds: a simple maroon
/// figure on sage, so testers never have to use their own photo.
Uint8List sampleAvatarJpeg() {
  const size = 512;
  final picture = img.Image(width: size, height: size);
  img.fill(picture, color: img.ColorRgb8(223, 235, 224));
  final maroon = img.ColorRgb8(140, 48, 72);
  final soft = img.ColorRgb8(180, 90, 114);
  // Shoulders, then head.
  img.fillCircle(picture, x: 256, y: 560, radius: 220, color: maroon);
  img.fillCircle(picture, x: 256, y: 210, radius: 104, color: soft);
  img.fillCircle(picture, x: 256, y: 210, radius: 96, color: maroon);
  return img.encodeJpg(picture, quality: 88);
}
