import 'package:material_ui/material_ui.dart';


/// Thin precision track: a hairline-thin inactive bed and a solid lumen
/// active part.
///
/// With [origin] (0..1 along the track, from the start edge) the active part
/// runs from the origin to the thumb — used for bipolar sliders such as
/// exposure, where the neutral value sits in the middle (and gets a tick).
class LumSliderTrackShape extends SliderTrackShape with BaseSliderTrackShape {
  const LumSliderTrackShape({required this.active, required this.inactive, this.origin});

  final Color active;
  final Color inactive;
  final double? origin;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) {
    final rect = getPreferredRect(parentBox: parentBox, offset: offset, sliderTheme: sliderTheme);
    if (rect.width <= 0) return;
    final canvas = context.canvas;
    final h = rect.height;
    final radius = Radius.circular(h / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), Paint()..color = inactive);

    final rtl = textDirection == TextDirection.rtl;
    double atFraction(double f) => rtl ? rect.right - f * rect.width : rect.left + f * rect.width;
    final start = origin == null ? (rtl ? rect.right : rect.left) : atFraction(origin!);
    final left = start < thumbCenter.dx ? start : thumbCenter.dx;
    final right = start < thumbCenter.dx ? thumbCenter.dx : start;
    final activeRect = Rect.fromLTRB(left, rect.top - 0.5, right, rect.bottom + 0.5);
    final opacity = isEnabled ? 1.0 : 0.4;
    if (activeRect.width > 0.5) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(activeRect, radius),
        Paint()..color = active.withValues(alpha: opacity),
      );
    }
    if (origin != null) {
      // Tick at the neutral value.
      final x = atFraction(origin!);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, rect.center.dy), width: 2, height: h + 6), radius),
        Paint()..color = inactive.withValues(alpha: (inactive.a * 2.4).clamp(0, 1)),
      );
    }
  }
}

/// Solid lumen thumb: a calm disc that grows a hair while dragged, with a
/// precision rim. No glow, no gradient.
class LumSliderThumbShape extends SliderComponentShape {
  const LumSliderThumbShape({required this.color, this.radius = 9});

  final Color color;
  final double radius;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => Size.fromRadius(radius + 2);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final r = radius + activationAnimation.value * 2;
    final enabled = enableAnimation.value > 0.5;
    final paint = Paint()
      ..color = enabled ? color : color.withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, r, paint);
    // Precision rim: 1 px lighter line, plus a hairline outer ring while
    // active so the thumb reads as "grabbed".
    canvas.drawCircle(
      center,
      r - 0.75,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x26FFFFFF),
    );
    if (activationAnimation.value > 0.01) {
      canvas.drawCircle(
        center,
        r + 4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color.withValues(alpha: 0.5 * activationAnimation.value),
      );
    }
  }
}
