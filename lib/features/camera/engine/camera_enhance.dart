import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Capture framing presets. 4:3 keeps the full sensor read-out; the others
/// crop centred at capture time so the saved frame matches what the
/// viewfinder masked.
enum CameraAspect {
  ratio43(4 / 3.0, '4:3'),
  ratio169(16 / 9, '16:9'),
  ratio11(1, '1:1');

  const CameraAspect(this.value, this.label);
  final double value;
  final String label;
}

/// Centred crop of a JPEG to [aspect] (width / height). No-op when the
/// source is already at (or narrower than) the target aspect.
Uint8List cropToAspect(Uint8List jpeg, CameraAspect aspect, {int quality = 95}) {
  if (aspect == CameraAspect.ratio43) return jpeg;
  final image = img.decodeImage(jpeg);
  if (image == null) return jpeg;
  final target = aspect.value;
  final w = image.width;
  final h = image.height;
  final ratio = w / h;
  img.Image cropped;
  if (ratio > target) {
    // Too wide: crop the width, centred.
    final cropW = (h * target).round();
    final left = ((w - cropW) / 2).round();
    cropped = img.copyCrop(image, x: left, y: 0, width: cropW, height: h);
  } else if (ratio < target - 0.001) {
    // Too tall: crop the height, centred.
    final cropH = (w / target).round();
    final top = ((h - cropH) / 2).round();
    cropped = img.copyCrop(image, x: 0, y: top, width: w, height: cropH);
  } else {
    return jpeg;
  }
  return img.encodeJpg(cropped, quality: quality);
}

/// The capture "pro finish": a conservative on-device develop pass that
/// makes camera JPEGs look like they came out of a tuned camera profile —
/// exposure lift, levels stretch, gray-world white balance and vibrance —
/// before the frame ever reaches the editor.
///
/// Deliberately gentle: it must never hurt an already-good capture, which
/// is why every correction is clamped hard and derived from percentiles of
/// the frame itself.
Uint8List proFinish(Uint8List jpeg, {int quality = 95, bool enabled = true}) {
  if (!enabled) return jpeg;
  final image = img.decodeImage(jpeg);
  if (image == null) return jpeg;
  final finished = proFinishRgba(
    image.getBytes(order: img.ChannelOrder.rgb),
    image.width,
    image.height,
  );
  final out = img.Image.fromBytes(
    width: image.width,
    height: image.height,
    bytes: finished.buffer,
    numChannels: 3,
    order: img.ChannelOrder.rgb,
  );
  // Preserve the capture's orientation metadata through re-encode.
  out.exif = image.exif;
  return img.encodeJpg(out, quality: quality);
}

/// Applies the quick develop to an RGB buffer (exposed for tests).
Uint8List proFinishRgba(Uint8List rgb, int width, int height) {
  // --- Stats from a downscaled copy (fast, robust). ---
  final small = _downscale(rgb, width, height, 256);
  final stats = _stats(small.$1, small.$2, small.$3);
  if (stats == null) return rgb;

  // --- Derive corrections (each hard-clamped: conservative by design). ---
  final meanLuma = stats.meanLuma;
  const targetLuma = 0.46;
  final ev =
      meanLuma <= 0.004 ? 0.0 : ((math.log(targetLuma / meanLuma) / math.ln2) * 0.5).clamp(-1.2, 1.2);
  final gain = math.pow(2.0, ev).toDouble();

  final avg = (stats.meanR + stats.meanG + stats.meanB) / 3;
  double wb(double mean) => avg <= 0 ? 1.0 : (1 + ((avg / mean) - 1) * 0.55).clamp(0.88, 1.12);
  final gainR = wb(stats.meanR);
  final gainG = wb(stats.meanG);
  final gainB = wb(stats.meanB);

  final black = (stats.lowPercentile - 0.02).clamp(0.0, 0.12) * 0.6;
  final white = (0.98 - stats.highPercentile).clamp(0.0, 0.12) * 0.6;
  final lo = black;
  final hi = 1 - white;
  final span = (hi - lo).clamp(0.5, 1.0);

  final vibrance = ((0.35 - stats.meanSaturation) * 0.6).clamp(0.0, 0.22);

  // --- Per-channel LUT for the linear part (fast path). ---
  Uint8List lut(double channelGain) {
    final table = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      var v = (i / 255) * gain * channelGain;
      v = (v - lo) / span;
      table[i] = (v.clamp(0.0, 1.0) * 255).round();
    }
    return table;
  }

  final lutR = lut(gainR);
  final lutG = lut(gainG);
  final lutB = lut(gainB);

  final out = Uint8List.fromList(rgb);
  final n = width * height;
  for (var i = 0; i < n; i++) {
    final o = i * 3;
    var r = lutR[rgb[o]] / 255;
    var g = lutG[rgb[o + 1]] / 255;
    var b = lutB[rgb[o + 2]] / 255;
    if (vibrance > 0) {
      // Quick vibrance: push saturation for mid-luma pixels only.
      final luma = 0.299 * r + 0.587 * g + 0.114 * b;
      final sat = (r - g).abs() > (g - b).abs() ? (r - g).abs() + (r - b).abs() * 0.5 : (g - b).abs() + (b - r).abs() * 0.5;
      if (sat < 0.5 && luma > 0.08 && luma < 0.92) {
        r = (luma + (r - luma) * (1 + vibrance)).clamp(0.0, 1.0);
        g = (luma + (g - luma) * (1 + vibrance)).clamp(0.0, 1.0);
        b = (luma + (b - luma) * (1 + vibrance)).clamp(0.0, 1.0);
      }
    }
    out[o] = (r * 255).round();
    out[o + 1] = (g * 255).round();
    out[o + 2] = (b * 255).round();
  }
  return out;
}

class _FrameStats {
  const _FrameStats(this.meanLuma, this.meanR, this.meanG, this.meanB, this.meanSaturation, this.lowPercentile, this.highPercentile);
  final double meanLuma;
  final double meanR;
  final double meanG;
  final double meanB;
  final double meanSaturation;
  final double lowPercentile;
  final double highPercentile;
}

_FrameStats? _stats(Uint8List rgb, int width, int height) {
  final n = width * height;
  if (n == 0) return null;
  var sumR = 0.0;
  var sumG = 0.0;
  var sumB = 0.0;
  var sumSat = 0.0;
  final luma = List<double>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    final o = i * 3;
    final r = rgb[o] / 255;
    final g = rgb[o + 1] / 255;
    final b = rgb[o + 2] / 255;
    sumR += r;
    sumG += g;
    sumB += b;
    final y = 0.299 * r + 0.587 * g + 0.114 * b;
    luma[i] = y;
    final mx = math.max(r, math.max(g, b));
    final mn = math.min(r, math.min(g, b));
    sumSat += mx == 0 ? 0 : (mx - mn) / mx;
  }
  luma.sort();
  double pct(double p) => luma[(p * (n - 1)).round().clamp(0, n - 1)];
  return _FrameStats(
    luma.reduce((a, b) => a + b) / n,
    sumR / n,
    sumG / n,
    sumB / n,
    sumSat / n,
    pct(0.02),
    pct(0.98),
  );
}

(Uint8List, int, int) _downscale(Uint8List rgb, int width, int height, int side) {
  if (width <= side && height <= side) return (rgb, width, height);
  final k = math.max(width, height) / side;
  final w = (width / k).round().clamp(1, side);
  final h = (height / k).round().clamp(1, side);
  final out = Uint8List(w * h * 3);
  for (var y = 0; y < h; y++) {
    final sy = (y * height ~/ h) * width;
    final dy = y * w;
    for (var x = 0; x < w; x++) {
      final so = (sy + x * width ~/ w) * 3;
      final do_ = (dy + x) * 3;
      out[do_] = rgb[so];
      out[do_ + 1] = rgb[so + 1];
      out[do_ + 2] = rgb[so + 2];
    }
  }
  return (out, w, h);
}
