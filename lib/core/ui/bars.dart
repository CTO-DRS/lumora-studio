import 'package:lumora/core/ui/controls.dart';
import 'package:lumora/core/ui/lumora_tokens.dart';
import 'package:lumora/core/ui/surfaces.dart';
import 'package:lumora/core/utils/haptics.dart';
import 'package:material_ui/material_ui.dart';

/// Flat top bar with a hairline rule — the page starts with a bench edge,
/// not a floating pill.
class LumAppBar extends StatelessWidget implements PreferredSizeWidget {
  const LumAppBar({super.key, this.title, this.actions = const [], this.leading, this.showBack = true});

  final Widget? title;
  final List<Widget> actions;
  final Widget? leading;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && (ModalRoute.of(context)?.impliesAppBarDismissal ?? false);
    final t = context.lumora;
    final theme = Theme.of(context);
    // Like AppBar: the Scaffold grants preferredSize.height + status-bar
    // padding, so the bar adds the status height to its own content here.
    final topPad = MediaQuery.paddingOf(context).top;
    return Container(
      height: topPad + 64,
      padding: EdgeInsets.only(top: topPad),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.hairline))),
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 4, 10, 4),
          child: Row(
            children: [
              if (leading != null)
                leading!
              else if (canPop)
                LumIconButton(
                  icon: Icons.arrow_back,
                  size: 40,
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.maybePop(context),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: DefaultTextStyle(
                  style: theme.textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: title ?? const SizedBox.shrink(),
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

/// One destination of [LumNavBar].
class NavItem {
  const NavItem({required this.icon, required this.selectedIcon, required this.label});

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Floating bottom navigation: a blurred raised panel (blur is earned —
/// this bar genuinely floats over scrolling content) with a raised Create
/// tile. The selected destination is marked by a lumen index tick.
class LumNavBar extends StatelessWidget {
  const LumNavBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.createLabel,
    required this.onCreate,
    super.key,
  }) : assert(items.length == 4, 'two items on each side of the create button');

  final List<NavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final String createLabel;
  final VoidCallback onCreate;

  static const barHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final duration = context.reduceMotion ? Duration.zero : const Duration(milliseconds: 240);
    // Slot 2 is the create tile.
    int slotOf(int item) => item < 2 ? item : item + 1;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: SizedBox(
          height: barHeight + 18,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Panel(
                blur: true,
                radius: LumoraTokens.rBar,
                height: barHeight,
                fill: t.panelRaised.withValues(alpha: 0.96),
                child: LayoutBuilder(
                  builder: (context, c) {
                    final slot = c.maxWidth / 5;
                    return Stack(
                      children: [
                        AnimatedPositionedDirectional(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          start: slotOf(selectedIndex) * slot + 8,
                          top: 6,
                          width: slot - 16,
                          bottom: 6,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(LumoraTokens.rTile),
                                color: t.lumen.withValues(alpha: t.isDark ? 0.10 : 0.14),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < 2; i++) Expanded(child: _item(context, i)),
                            const Expanded(child: SizedBox()),
                            for (var i = 2; i < 4; i++) Expanded(child: _item(context, i)),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
              PositionedDirectional(top: 0, bottom: 6, child: _CreateTile(label: createLabel, onTap: onCreate)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int i) {
    final item = items[i];
    final active = i == selectedIndex;
    final t = context.lumora;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: () {
          Haptics.selection();
          onSelected(i);
        },
        radius: 36,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(active ? item.selectedIcon : item.icon, color: active ? t.lumen : t.inkMuted, size: 22),
            const SizedBox(height: 4),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: active ? t.ink : t.inkMuted,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateTile extends StatelessWidget {
  const _CreateTile({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: PressScale(
        scale: 0.94,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Haptics.light();
            onTap();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: t.lumen,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.ink.withValues(alpha: 0.14)),
                ),
                child: Icon(Icons.add_rounded, color: t.lumenInk, size: 28),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(color: t.ink, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Editor tool-rail tile: compact rounded square + label. Active = amber.
class ToolTile extends StatelessWidget {
  const ToolTile({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    super.key,
    this.width = 64,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final theme = Theme.of(context);
    return Semantics(
      selected: active,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: 70,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: active ? t.lumen : t.panelSunken.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(LumoraTokens.rTile),
                  border: Border.all(color: active ? t.lumenDeep : t.hairline, width: active ? 1.4 : 1),
                ),
                child: Icon(icon, size: 21, color: active ? t.lumenInk : t.ink),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: active ? t.ink : t.inkMuted,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
