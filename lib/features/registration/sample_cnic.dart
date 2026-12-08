import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../../core/images/photo_processing.dart';
import 'cnic_input.dart';

/// Makes clearly labelled sample CNIC data for demonstration builds, so
/// nobody has to enter or photograph a real identity card.
class SampleCnic {
  const SampleCnic();

  /// "00000-nnnnnnn-n": no region uses 00000, so this is never a real
  /// number, while still passing the number format check.
  String number([math.Random? random]) {
    final r = random ?? math.Random();
    final middle =
        '${1 + r.nextInt(9)}'
        '${List.generate(6, (_) => r.nextInt(10)).join()}';
    return CnicInputFormatter.format('00000$middle${r.nextInt(10)}');
  }

  /// A 1600 x 1010 card image marked "SAMPLE - NOT A REAL CNIC".
  Future<ProcessedPhoto> photo({required bool front}) async {
    final bytes = await Isolate.run(() => drawCard(front: front));
    return ProcessedPhoto(bytes: bytes, width: 1600, height: 1010);
  }

  /// The card image itself (JPEG bytes). Runs in an isolate from [photo].
  static Uint8List drawCard({required bool front}) {
    final card = img.Image(width: 1600, height: 1010);
    img.fill(card, color: img.ColorRgb8(223, 235, 224));
    final maroon = img.ColorRgb8(140, 48, 72);
    final ink = img.ColorRgb8(81, 64, 71);
    img.fillRect(card, x1: 0, y1: 0, x2: 1600, y2: 150, color: maroon);
    img.drawString(
      card,
      'ZYVO DEMO - SAMPLE CARD',
      font: img.arial48,
      x: 60,
      y: 50,
      color: img.ColorRgb8(255, 255, 255),
    );
    img.drawString(
      card,
      'SAMPLE - NOT A REAL CNIC',
      font: img.arial48,
      x: 60,
      y: 260,
      color: maroon,
    );
    img.drawString(
      card,
      front
          ? 'Front side (illustration only)'
          : 'Back side (illustration only)',
      font: img.arial24,
      x: 60,
      y: 350,
      color: ink,
    );
    for (var i = 0; i < 5; i++) {
      img.fillRect(
        card,
        x1: 60,
        y1: 470 + i * 90,
        x2: 60 + 900 - i * 120,
        y2: 500 + i * 90,
        color: img.ColorRgb8(185, 210, 189),
      );
    }
    img.fillRect(
      card,
      x1: 1160,
      y1: 300,
      x2: 1500,
      y2: 760,
      color: img.ColorRgb8(245, 232, 236),
    );
    return img.encodeJpg(card, quality: 85);
  }
}

final sampleCnicProvider = Provider<SampleCnic>((ref) => const SampleCnic());
