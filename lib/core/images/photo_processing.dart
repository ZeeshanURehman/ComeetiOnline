import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

/// Problems found in a CNIC photo before upload.
enum PhotoIssue { blurry, glare, tooSmall }

@immutable
class ProcessedPhoto {
  const ProcessedPhoto({
    required this.bytes,
    required this.width,
    required this.height,
    this.issues = const {},
  });

  /// JPEG without any metadata (no EXIF, GPS or camera details).
  final Uint8List bytes;
  final int width;
  final int height;
  final Set<PhotoIssue> issues;
}

class PhotoProcessingException implements Exception {
  const PhotoProcessingException();
}

// Thresholds are deliberately lenient: the photo is only flagged when it is
// clearly unreadable, and the user can still choose to send it.
const _cnicMaxSide = 2000;
const _cnicMinLongSide = 800;
const _cnicMinShortSide = 500;
const _blurThreshold = 40.0; // variance of the Laplacian on 0-255 luma
const _glareThreshold = 0.06; // share of nearly white pixels
const _avatarSize = 512;

img.Image _decodeUpright(Uint8List raw) {
  final decoded = img.decodeImage(raw);
  if (decoded == null) throw const PhotoProcessingException();
  // Apply the camera's rotation, then drop all metadata.
  final upright = img.bakeOrientation(decoded);
  upright.exif = img.ExifData();
  return upright;
}

/// Sharpness estimate: variance of the Laplacian of a downscaled greyscale copy.
double blurScore(img.Image image) {
  final small = img.grayscale(
    img.copyResize(
      image,
      width: image.width >= image.height ? 640 : null,
      height: image.height > image.width ? 640 : null,
      interpolation: img.Interpolation.average,
    ),
  );
  final w = small.width;
  final h = small.height;
  final luma = List<double>.generate(
    w * h,
    (i) => small.getPixel(i % w, i ~/ w).r.toDouble(),
  );
  var sum = 0.0;
  var sumSq = 0.0;
  var n = 0;
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      final lap =
          luma[i - w] + luma[i + w] + luma[i - 1] + luma[i + 1] - 4 * luma[i];
      sum += lap;
      sumSq += lap * lap;
      n++;
    }
  }
  if (n == 0) return 0;
  final mean = sum / n;
  return sumSq / n - mean * mean;
}

/// Share of nearly white pixels, a sign of flash or light reflecting off the card.
double glareRatio(img.Image image) {
  final small = img.copyResize(
    image,
    width: 320,
    interpolation: img.Interpolation.average,
  );
  var bright = 0;
  for (final p in small) {
    if (img.getLuminanceRgb(p.r, p.g, p.b) >= 250) bright++;
  }
  return bright / (small.width * small.height);
}

ProcessedPhoto processCnicPhoto(Uint8List raw) {
  var image = _decodeUpright(raw);
  final longSide = image.width > image.height ? image.width : image.height;
  final shortSide = image.width > image.height ? image.height : image.width;
  final issues = <PhotoIssue>{};
  if (longSide < _cnicMinLongSide || shortSide < _cnicMinShortSide) {
    issues.add(PhotoIssue.tooSmall);
  }
  if (longSide > _cnicMaxSide) {
    image = image.width >= image.height
        ? img.copyResize(
            image,
            width: _cnicMaxSide,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: _cnicMaxSide,
            interpolation: img.Interpolation.average,
          );
    image.exif = img.ExifData();
  }
  if (blurScore(image) < _blurThreshold) issues.add(PhotoIssue.blurry);
  if (glareRatio(image) > _glareThreshold) issues.add(PhotoIssue.glare);
  return ProcessedPhoto(
    bytes: img.encodeJpg(image, quality: 88),
    width: image.width,
    height: image.height,
    issues: issues,
  );
}

ProcessedPhoto processAvatarPhoto(Uint8List raw) {
  final square = img.copyResizeCropSquare(
    _decodeUpright(raw),
    size: _avatarSize,
    interpolation: img.Interpolation.average,
  )..exif = img.ExifData();
  return ProcessedPhoto(
    bytes: img.encodeJpg(square, quality: 85),
    width: _avatarSize,
    height: _avatarSize,
  );
}

/// Runs the processing off the UI thread. Tests override this provider.
class PhotoProcessor {
  const PhotoProcessor();

  Future<ProcessedPhoto> cnic(Uint8List raw) => compute(processCnicPhoto, raw);
  Future<ProcessedPhoto> avatar(Uint8List raw) =>
      compute(processAvatarPhoto, raw);
}

final photoProcessorProvider = Provider<PhotoProcessor>(
  (ref) => const PhotoProcessor(),
);
