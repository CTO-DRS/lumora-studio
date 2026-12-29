import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lumora/core/ui/ui.dart';
import 'package:lumora/core/utils/haptics.dart';
import 'package:lumora/core/utils/l10n_ext.dart';
import 'package:lumora/features/settings/data/settings_controller.dart';
import 'package:material_ui/material_ui.dart';

/// First-run tips: four swipeable cards presented as bench plates with
/// viewfinder corners. Shown once; can be reopened from Settings.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(settingsControllerProvider.notifier).setOnboardingDone();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final t = context.lumora;
    final tips = <(IconData, Color, String, String)>[
      (Icons.lock_outline, t.indigo, l.tipPrivateTitle, l.tipPrivateBody),
      (Icons.auto_awesome, t.lime, l.tipLooksTitle, l.tipLooksBody),
      (Icons.psychology_alt_outlined, t.azure, l.tipAiTitle, l.tipAiBody),
      (Icons.document_scanner_outlined, t.mint, l.tipToolsTitle, l.tipToolsBody),
    ];
    final last = _index == tips.length - 1;
    return LumoraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 0),
                child: Row(
                  children: [
                    const AppLogo(size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.appTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(onPressed: _finish, child: Text(l.skip)),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: tips.length,
                  onPageChanged: (i) {
                    Haptics.selection();
                    setState(() => _index = i);
                  },
                  itemBuilder: (context, i) {
                    final (icon, color, title, body) = tips[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Panel(
                            radius: 24,
                            fill: t.panel,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '0${i + 1}',
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        color: t.lumen,
                                        fontFamily: kLumoraMonoFont,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '/ 0${tips.length}',
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: t.inkFaint,
                                        fontFamily: kLumoraMonoFont,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                BracketFrame(
                                  inset: 10,
                                  bracketLength: 22,
                                  thickness: 2,
                                  child: Padding(
                                    padding: const EdgeInsets.all(28),
                                    child: TweenAnimationBuilder<double>(
                                      key: ValueKey(i),
                                      tween: Tween(begin: 0.85, end: 1),
                                      duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
                                      curve: Curves.easeOutBack,
                                      builder: (_, v, child) => Transform.scale(scale: v, child: child),
                                      child: ToolOrb(icon: icon, color: color, size: 112),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 22),
                                Text(
                                  title,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  body,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(color: t.inkMuted, height: 1.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: (_index + 1) / tips.length,
                    minHeight: 3,
                    backgroundColor: t.trackInactive,
                    valueColor: AlwaysStoppedAnimation(t.lumen),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: double.infinity,
                  child: LumButton(
                    expand: true,
                    height: 52,
                    onPressed: last
                        ? _finish
                        : () =>
                              _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic),
                    label: last ? l.getStarted : l.next,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
