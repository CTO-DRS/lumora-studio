import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lumora/features/camera/engine/camera_enhance.dart';

/// Builds a synthetic RGB frame of [width]×[height] filled by [pixel].
Uint8List frame(int width, int height, Uint8List Function(int x, int y) pixel) {
  final out = Uint8List(width * height * 3);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final o = (y * width + x) * 3;
      final p = pixel(x, y);
      out[o] = p[0];
      out[o + 1] = p[1];
      out[o + 2] = p[2];
    }
  }
  return out;
}

double meanLuma(Uint8List rgb) {
  var sum = 0.0;
  final n = rgb.length ~/ 3;
  for (var i = 0; i < n; i++) {
    final o = i * 3;
    sum += 0.299 * rgb[o] + 0.587 * rgb[o + 1] + 0.114 * rgb[o + 2];
  }
  return sum / n / 255;
}

void main() {
  group('proFinishRgba', () {
    test('lifts an underexposed dark frame towards the target luma', () {
      // A dark frame with sensor-like noise (mean luma ≈ 0.2).
      final rnd = List<int>.generate(97, (i) => (i * 37) % 61);
      final dark = frame(96, 96, (x, y) {
        final n = rnd[(x * 7 + y * 13) % rnd.length];
        return Uint8List.fromList([(30 + n).clamp(0, 255), (28 + n).clamp(0, 255), (33 + n).clamp(0, 255)]);
      });
      final out = proFinishRgba(dark, 96, 96);
      final before = meanLuma(dark);
      final after = meanLuma(out);
      expect(before, lessThan(0.25));
      // A decisive but bounded lift.
      expect(after, greaterThan(before * 1.3));
      expect(after, lessThan(0.8));
      // Nothing crushed to black, nothing clipped to white.
      for (var i = 0; i < out.length; i++) {
        expect(out[i], inInclusiveRange(1, 254));
      }
    });

    test('leaves an already-correct frame almost untouched', () {
      // Mid-gray with a slight gradient — already near the 0.46 target.
      final good = frame(64, 64, (x, y) {
        final v = (112 + x).clamp(0, 255);
        return Uint8List.fromList([v, v, v]);
      });
      final before = meanLuma(good);
      final out = proFinishRgba(good, 64, 64);
      expect((meanLuma(out) - before).abs(), lessThan(0.06));
    });

    test('narrows a colour cast (gray-world white balance)', () {
      // Strong blue cast on a neutral gray scene.
      final cast = frame(64, 64, (x, y) => Uint8List.fromList([96, 96, 140]));
      final out = proFinishRgba(cast, 64, 64);
      double channel(int i) {
        var sum = 0.0;
        final n = out.length ~/ 3;
        for (var p = 0; p < n; p++) {
          sum += out[p * 3 + i];
        }
        return sum / n;
      }

      final spreadBefore = (140 - 96).toDouble();
      final spreadAfter = (channel(2) - (channel(0) + channel(1)) / 2).abs();
      expect(spreadAfter, lessThan(spreadBefore * 0.75));
    });

    test('never clips highlights on a bright frame', () {
      final bright = frame(64, 64, (x, y) => Uint8List.fromList([225, 228, 232]));
      final out = proFinishRgba(bright, 64, 64);
      for (var i = 0; i < out.length; i++) {
        expect(out[i], lessThanOrEqualTo(255));
      }
      // No channel pushed to pure white.
      double channelMax(int i) {
        var mx = 0;
        for (var p = i; p < out.length; p += 3) {
          if (out[p] > mx) mx = out[p];
        }
        return mx.toDouble();
      }
      expect(channelMax(0), lessThan(255));
    });
  });

  group('cropToAspect', () {
    Uint8List jpegOf(int w, int h) {
      final image = img.Image(width: w, height: h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          image.setPixelRgb(x, y, x % 255, y % 255, 128);
        }
      }
      return img.encodeJpg(image, quality: 90);
    }

    test('16:9 crops a 4:3 frame vertically, centred', () {
      final cropped = cropToAspect(jpegOf(400, 300), CameraAspect.ratio169);
      final image = img.decodeImage(cropped)!;
      expect(image.width, 400);
      expect(image.height, closeTo(400 / (16 / 9), 2));
      expect(image.width / image.height, closeTo(16 / 9, 0.02));
    });

    test('1:1 crops to a square', () {
      final cropped = cropToAspect(jpegOf(400, 300), CameraAspect.ratio11);
      final image = img.decodeImage(cropped)!;
      expect(image.width, image.height);
    });

    test('4:3 is a no-op on the sensor frame', () {
      final source = jpegOf(400, 300);
      expect(cropToAspect(source, CameraAspect.ratio43), same(source));
    });
  });
}
