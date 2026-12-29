import 'dart:ui' as ui;

import 'package:lumora/core/ui/lumora_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The Lumora "index tick": a short luminous bar on the *start* edge of a
/// selected element — the visual voice of selection in the whole app
/// (contact-sheet index marks).
///
/// Painted by [Panel] when `tick: true`, or used standalone in tight rows.
class AccentTick extends StatelessWidget {
  const AccentTick({super.key, this.width = 3, this.height = 16, this.color, this.radius = 2});

  final double width;
  final double height;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color ?? context.lumora.lumen,
      borderRadius: BorderRadius.all(Radius.circular(radius)),
    ),
  );
}

/// A matte panel: layered solid fill, a 1 px hairline border, an optional
/// inner top-edge light (the last paper edge catching the bench lamp) and an
/// optional start-edge [AccentTick] for selection.
///
/// Keep [blur] for bars and sheets that actually float over content
/// (nav bar, editor toolbars). Scrolling lists use the pre-tinted [fill] —
/// it looks the same and costs nothing.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    this.child,
    this.radius = LumoraTokens.rCard,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.blur = false,
    this.fill,
    this.borderColor,
    this.borderWidth = 1,
    this.active = false,
    this.tick = false,
    this.circle = false,
    this.clip = true,
    this.edgeLight = false,
  });

  final Widget? child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final bool blur;
  final Color? fill;
  final Color? borderColor;
  final double borderWidth;

  /// Uses the active hairline (amber at rest opacity).
  final bool active;

  /// Draws the start-edge index tick of selection.
  final bool tick;
  final bool circle;
  final bool clip;

  /// A 1 px light line just inside the top edge.
  final bool edgeLight;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final shape = circle ? null : BorderRadius.circular(radius);
    final line = borderColor ?? (active ? t.hairlineStrong : t.hairline);
    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        color: fill ?? t.panel,
        borderRadius: shape,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
      ),
      child: Stack(
        children: [
          if (edgeLight && !circle)
            PositionedDirectional(
              start: radius * 0.25,
              end: radius * 0.25,
              top: 0,
              child: Container(height: 1, color: t.ink.withValues(alpha: t.isDark ? 0.07 : 0.5)),
            ),
          if (tick && !circle)
            PositionedDirectional(
              start: 0,
              top: radius * 0.3,
              bottom: radius * 0.3,
              child: AccentTick(width: borderWidth + 2, radius: borderWidth),
            ),
          if (padding == null)
            child ?? const SizedBox.shrink()
          else
            Padding(padding: padding!, child: child),
        ],
      ),
    );
    if (blur) {
      content = BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: t.blurSigma, sigmaY: t.blurSigma), child: content);
    }
    if (blur || clip) {
      content = circle ? ClipOval(child: content) : ClipRRect(borderRadius: shape!, child: content);
    }
    if (borderWidth > 0) {
      content = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          border: Border.all(color: line, width: borderWidth),
        ),
        child: content,
      );
    }
    if (width != null || height != null) content = SizedBox(width: width, height: height, child: content);
    if (margin != null) content = Padding(padding: margin!, child: content);
    return content;
  }
}

/// Camera-viewfinder corner brackets. Reserved for camera-like and hero
/// contexts: scanner empty state, home hero, collage canvas, onboarding.
class BracketFrame extends StatelessWidget {
  const BracketFrame({
    required this.child,
    super.key,
    this.color,
    this.inset = 12,
    this.bracketLength = 20,
    this.thickness = 2,
    this.padding = EdgeInsets.zero,
  });

  /// Rounded corner joins are unused on purpose: crisp right angles read as
  /// optical, like real viewfinder marks.

  final Widget child;
  final Color? color;
  final double inset;
  final double bracketLength;
  final double thickness;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _BracketPainter(
        color: color ?? context.lumora.lumen.withValues(alpha: 0.85),
        inset: inset,
        length: bracketLength,
        thickness: thickness,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _BracketPainter extends CustomPainter {
  const _BracketPainter({required this.color, required this.inset, required this.length, required this.thickness});

  final Color color;
  final double inset;
  final double length;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round;
    final l = length;

    void corner(Offset origin, int dx, int dy) {
      final path = Path()
        ..moveTo(origin.dx + dx * l, origin.dy)
        ..lineTo(origin.dx, origin.dy)
        ..lineTo(origin.dx, origin.dy + dy * l);
      canvas.drawPath(path, paint);
    }

    final x0 = inset;
    final x1 = size.width - inset;
    final y0 = inset;
    final y1 = size.height - inset;
    corner(Offset(x0, y0), 1, 1);
    corner(Offset(x1, y0), -1, 1);
    corner(Offset(x1, y1), -1, -1);
    corner(Offset(x0, y1), 1, -1);
  }

  @override
  bool shouldRepaint(_BracketPainter old) =>
      old.color != color || old.inset != inset || old.length != length || old.thickness != thickness;
}

/// The Light Bench canvas: warm graphite base, a very faint enlarger lamp at
/// the top (dark only) and a gentle edge vignette that focuses the centre.
/// Painted once — no animation, no blur — behind a [RepaintBoundary].
class LumoraBackground extends StatelessWidget {
  const LumoraBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    return DecoratedBox(
      decoration: BoxDecoration(color: t.background),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: IgnorePointer(child: CustomPaint(painter: _BenchPainter(tokens: t))),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _BenchPainter extends CustomPainter {
  const _BenchPainter({required this.tokens});
  final LumoraTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final t = tokens;
    if (t.topLight.a > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: const Alignment(0, -0.25),
            colors: [t.topLight, t.topLight.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }
    if (t.vignette.a > 0) {
      final center = Alignment.center.alongSize(size);
      final radius = size.longestSide * 0.75;
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(center, radius, [t.vignette.withValues(alpha: 0), t.vignette]),
      );
    }
  }

  @override
  bool shouldRepaint(_BenchPainter old) => old.tokens != tokens;
}

/// Scale-down-on-press feedback (skipped when the OS reduces motion).
class PressScale extends StatefulWidget {
  const PressScale({required this.child, super.key, this.enabled = true, this.scale = 0.965});

  final Widget child;
  final bool enabled;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || context.reduceMotion) return widget.child;
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Cross-fade between two values with a subtle rise — the system's standard
/// transition for swapped content (search ↔ title, panel tabs, …).
class FadeThrough extends StatelessWidget {
  const FadeThrough({required this.child, super.key, this.duration = const Duration(milliseconds: 200)});

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: context.reduceMotion ? Duration.zero : duration,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
