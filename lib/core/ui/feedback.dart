import 'dart:async';

import 'package:lumora/core/ui/lumora_tokens.dart';
import 'package:lumora/core/ui/surfaces.dart';
import 'package:material_ui/material_ui.dart';

/// Toast tones with their signal colour and icon.
enum LumToastTone { neutral, success, danger, info, beam }

/// The system toast: a floating bench panel with a tone dot, replacing
/// bare SnackBars so every confirmation speaks the same language.
void showLumToast(BuildContext context, String message, {LumToastTone tone = LumToastTone.neutral, SnackBarAction? action}) {
  final t = context.lumora;
  final (Color color, IconData icon) = switch (tone) {
    LumToastTone.success => (t.success, Icons.check_circle_outline),
    LumToastTone.danger => (t.danger, Icons.error_outline),
    LumToastTone.info => (t.info, Icons.info_outline),
    LumToastTone.beam => (t.lumen, Icons.bolt_outlined),
    LumToastTone.neutral => (t.inkMuted, Icons.check),
  };
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 2600),
        content: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        action: action,
      ),
    );
}

/// A loading bone: soft panel-coloured block with a slow pulse. Skeletons
/// keep the final layout visible instead of a bare spinner.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 8, this.color});

  final double? width;
  final double height;
  final double radius;
  final Color? color;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 0.8).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: widget.color ?? t.panelSunken,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: t.hairline),
        ),
      ),
    );
  }
}

/// A full project-card-sized skeleton used while the repository stream
/// loads on Home / Projects.
class SkeletonTile extends StatelessWidget {
  const SkeletonTile({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    return Panel(
      radius: LumoraTokens.rPanel,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: Skeleton(height: double.infinity, radius: 14, color: t.panelSunken)),
            const SizedBox(height: 10),
            const Padding(
              padding: EdgeInsetsDirectional.only(start: 4, end: 24),
              child: Skeleton(height: 12),
            ),
            const SizedBox(height: 6),
            const Padding(
              padding: EdgeInsetsDirectional.only(start: 4),
              child: Skeleton(width: 96, height: 10),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

/// Grid of [SkeletonTile]s matching the project grid geometry.
class ProjectsSkeletonGrid extends StatelessWidget {
  const ProjectsSkeletonGrid({super.key, this.tiles = 4});

  final int tiles;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 230,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.98,
        ),
        itemCount: tiles,
        itemBuilder: (_, _) => const SkeletonTile(),
      ),
    );
  }
}

/// Debounced value helper for search fields and preview scheduling.
class Debouncer {
  Debouncer(this.duration);

  final Duration duration;
  Timer? _timer;

  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(duration, action);
  }

  void dispose() => _timer?.cancel();
}
