import 'package:lumora/core/ui/lumora_tokens.dart';
import 'package:lumora/core/ui/surfaces.dart';
import 'package:material_ui/material_ui.dart';

/// Standard header for every bottom sheet: index tick, title, optional
/// subtitle, optional trailing control. One component everywhere — the
/// create sheet, AI tools, export, history, download gates.
class LumSheetHeader extends StatelessWidget {
  const LumSheetHeader({required this.title, super.key, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 12),
      child: Row(
        children: [
          const AccentTick(),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(color: context.lumora.inkMuted),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Standard primary/secondary action row for sheets.
class LumSheetActions extends StatelessWidget {
  const LumSheetActions({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 16),
    child: Row(children: children),
  );
}

/// The header used on top of the editors' floating bars: title on the
/// start, mono counter on the end (history steps, page counts).
class LumCountHeader extends StatelessWidget {
  const LumCountHeader({required this.title, required this.count, super.key, this.of});

  final String title;
  final int count;
  final int? of;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        ),
        Text(
          of == null ? '$count' : '${count.toString().padLeft(2, '0')} / ${of!.toString().padLeft(2, '0')}',
          style: theme.textTheme.labelMedium?.copyWith(
            color: t.inkMuted,
            fontFamily: kLumoraMonoFont,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
