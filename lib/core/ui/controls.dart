import 'package:lumora/core/ui/lumora_tokens.dart';
import 'package:lumora/core/ui/surfaces.dart';
import 'package:lumora/core/utils/haptics.dart';
import 'package:material_ui/material_ui.dart';

/// The primary call to action: solid lumen amber, dark warm ink, quiet
/// geometry. One button on a screen may be amber — the system's contract.
class LumButton extends StatelessWidget {
  const LumButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.height = 48,
    this.expand = false,
    this.danger = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  /// Compact variant for bars.
  const LumButton.small({required this.label, required this.onPressed, super.key, this.icon, this.danger = false})
    : height = 38,
      expand = false,
      padding = const EdgeInsets.symmetric(horizontal: 16);

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;
  final bool danger;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(LumoraTokens.rButton);
    final fill = danger ? t.danger : t.lumen;
    final ink = danger ? const Color(0xFF2B0605) : t.lumenInk;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: ink,
        fontWeight: FontWeight.w600,
        fontSize: height >= 44 ? 15 : 14,
      ),
    );
    final body = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18, color: ink), const SizedBox(width: 8)],
        Flexible(child: text),
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: PressScale(
        enabled: enabled,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.45,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: enabled ? fill : fill.withValues(alpha: 0.75),
              borderRadius: radius,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: enabled
                    ? () {
                        Haptics.light();
                        onPressed!();
                      }
                    : null,
                child: SizedBox(height: height, child: Padding(padding: padding, child: body)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary action: hairline outline on a panel fill. No fill competition.
class LumOutlineButton extends StatelessWidget {
  const LumOutlineButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.height = 48,
    this.expand = false,
    this.danger = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final bool expand;
  final bool danger;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(LumoraTokens.rButton);
    final tone = danger ? t.danger : t.ink;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(color: enabled ? tone : t.inkFaint, fontWeight: FontWeight.w600),
    );
    final body = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 18, color: enabled ? tone : t.inkFaint), const SizedBox(width: 8)],
        Flexible(child: text),
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: PressScale(
        enabled: enabled,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Material(
            color: t.panelSunken,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: danger ? t.danger.withValues(alpha: 0.5) : t.hairline),
            ),
            child: InkWell(
              borderRadius: radius,
              onTap: enabled
                  ? () {
                      Haptics.light();
                      onPressed!();
                    }
                  : null,
              child: SizedBox(height: height, child: Padding(padding: padding, child: body)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Square-ish icon button with a hairline border — the app-bar and bar
/// control. Selection state is an amber border and ink (never a fill).
class LumIconButton extends StatelessWidget {
  const LumIconButton({
    required this.icon,
    super.key,
    this.onPressed,
    this.tooltip,
    this.size = 40,
    this.selected = false,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final bool selected;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(LumoraTokens.rTile);
    Widget button = DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? t.lumen.withValues(alpha: t.isDark ? 0.14 : 0.16) : t.panelSunken.withValues(alpha: 0.6),
        borderRadius: radius,
        border: Border.all(color: selected ? t.lumen : t.hairline, width: selected ? 1.4 : 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: Center(
            child: Icon(
              icon,
              size: size * 0.5,
              color: selected
                  ? (iconColor ?? t.lumen)
                  : enabled
                  ? (iconColor ?? t.ink)
                  : t.inkFaint,
            ),
          ),
        ),
      ),
    );
    button = SizedBox(width: size, height: size, child: button);
    button = Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: tooltip,
      excludeSemantics: tooltip != null,
      child: PressScale(enabled: enabled, child: button),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}

/// A muted tool tile: rounded square, ink-coloured icon on a faint tint of
/// its own [color], hairline border. Selection is the amber treatment, not
/// a gradient — the tool's colour stays as identity, not as state.
class ToolOrb extends StatelessWidget {
  const ToolOrb({required this.icon, required this.color, super.key, this.size = 56, this.selected = false});

  final IconData icon;
  final Color color;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final radius = BorderRadius.circular(size * 0.26);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? t.lumen : color.withValues(alpha: t.isDark ? 0.16 : 0.12),
        borderRadius: radius,
        border: Border.all(color: selected ? t.lumenDeep : color.withValues(alpha: 0.35), width: selected ? 1.4 : 1),
      ),
      child: Icon(icon, color: selected ? t.lumenInk : color, size: size * 0.46),
    );
  }
}

/// A quiet tag: hairline outline, muted ink. Never competes with content.
class LumChip extends StatelessWidget {
  const LumChip({required this.label, super.key, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LumoraTokens.rChip),
        border: Border.all(color: t.hairline),
        color: t.panelSunken.withValues(alpha: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: t.inkMuted), const SizedBox(width: 5)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(color: t.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

/// A lab-meter statistic: mono value over a muted label, separated by
/// hairlines. Used in the home activity strip.
class StatTile extends StatelessWidget {
  const StatTile({required this.value, required this.label, super.key, this.accent = false});

  final int value;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value.toString(),
            style: theme.textTheme.titleLarge?.copyWith(
              color: accent ? t.lumen : t.ink,
              fontFamily: kLumoraMonoFont,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.labelSmall?.copyWith(color: t.inkMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

/// Section heading: eyebrow-level label with the amber index dash.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const AccentTick(height: 12, width: 3),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.1),
          ),
        ),
        ?trailing,
      ],
    );
  }
}
