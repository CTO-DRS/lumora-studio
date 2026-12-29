import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lumora/core/providers.dart';
import 'package:lumora/core/router/app_router.dart';
import 'package:lumora/core/ui/ui.dart';
import 'package:lumora/core/utils/haptics.dart';
import 'package:lumora/core/utils/l10n_ext.dart';
import 'package:lumora/features/ai/domain/model_registry.dart';
import 'package:lumora/features/ai/presentation/ai_tools_sheet.dart';
import 'package:lumora/features/home/presentation/launchers.dart';
import 'package:lumora/features/home/presentation/project_grid.dart';
import 'package:lumora/features/projects/data/project_repository.dart';
import 'package:lumora/features/settings/data/settings_controller.dart';
import 'package:material_ui/material_ui.dart';

export 'project_grid.dart' show projectDisplayName;

/// Projects shown on Home; the Projects tab lists all of them.
const kHomeProjectLimit = 6;

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  ProjectFilter _filter = ProjectFilter.all;
  bool _onboardingShown = false;
  bool _searching = false;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _maybeShowOnboarding(AppSettings settings) {
    if (_onboardingShown || !settings.loaded || settings.onboardingDone) return;
    _onboardingShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.push('/welcome'));
    });
  }

  void _toggleSearch() {
    Haptics.selection();
    setState(() {
      _searching = !_searching;
      if (!_searching) _search.clear();
    });
  }

  /// The model-backed tools, opened on a freshly picked photo.
  List<AiToolCard> _aiCards(BuildContext context) {
    final l = context.l10n;
    final t = context.lumora;
    AiToolCard card(IconData icon, Color color, String label, QuickAction action, [AiTool? tool]) => AiToolCard(
      icon: icon,
      color: color,
      label: label,
      tool: tool,
      onTap: () => pickAndEditPhoto(context, action: action),
    );
    return [
      card(Icons.content_cut, t.indigo, l.aiRemoveBg, QuickAction.removeBackground, AiTool.removeBackground),
      card(Icons.auto_fix_high, t.lime, l.aiAutoEnhance, QuickAction.autoEnhance),
      card(Icons.blur_on, t.azure, l.aiBlurBg, QuickAction.blurBackground, AiTool.backgroundBlur),
      card(Icons.person_outline, t.teal, l.aiPortraitBg, QuickAction.cutOutPerson, AiTool.cutOutPerson),
      card(Icons.cleaning_services_outlined, t.mint, l.aiEraser, QuickAction.eraser, AiTool.eraser),
      card(Icons.face_retouching_natural, t.pink, l.aiRetouch, QuickAction.retouch, AiTool.portraitRetouch),
      AiToolCard(
        icon: Icons.document_scanner_outlined,
        color: t.teal,
        label: l.docScanner,
        onTap: () => context.push('/scan'),
      ),
      card(Icons.open_in_full, t.indigo, l.aiUpscale, QuickAction.upscale, AiTool.upscale),
      // v1.3.x smart tools on the home sheet too.
      card(Icons.layers_clear_outlined, t.azure, l.aiDepthBlur, QuickAction.depthBlur, AiTool.depthBlur),
      card(Icons.highlight_outlined, t.lime, l.aiRelight, QuickAction.relight, AiTool.relight),
      card(Icons.person_remove_outlined, t.mint, l.aiErasePerson, QuickAction.erasePerson, AiTool.erasePerson),
      card(Icons.touch_app_outlined, t.pink, l.aiSelectObject, QuickAction.selectObject, AiTool.selectObject),
      // v1.4 "Faces": face-aware retouch on the home sheet too.
      card(Icons.spa_outlined, t.pink, l.aiFaceRetouch, QuickAction.faceRetouch, AiTool.faceRetouch),
      card(Icons.visibility_outlined, t.azure, l.aiEyeBrighten, QuickAction.eyeBrighten, AiTool.eyeBrighten),
      card(
        Icons.sentiment_very_satisfied_outlined,
        t.teal,
        l.aiTeethWhiten,
        QuickAction.teethWhiten,
        AiTool.teethWhiten,
      ),
      // v1.4 "Sky & scene": sky deepen on the home sheet too.
      card(Icons.filter_drama_outlined, t.azure, l.aiSkyDeepen, QuickAction.skyDeepen, AiTool.skyDeepen),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.lumora;
    _maybeShowOnboarding(ref.watch(settingsControllerProvider));
    final tools = <(IconData, String, Color, VoidCallback)>[
      (
        Icons.content_cut,
        l.aiRemoveBg,
        t.indigo,
        () => pickAndEditPhoto(context, action: QuickAction.removeBackground),
      ),
      (Icons.auto_fix_high, l.aiAutoEnhance, t.teal, () => pickAndEditPhoto(context, action: QuickAction.autoEnhance)),
      (Icons.open_in_full, l.aiUpscale, t.pink, () => pickAndEditPhoto(context, action: QuickAction.upscale)),
      (
        Icons.cleaning_services_outlined,
        l.aiEraser,
        t.mint,
        () => pickAndEditPhoto(context, action: QuickAction.eraser),
      ),
      (Icons.document_scanner_outlined, l.scanDocument, t.lime, () => context.push('/scan')),
      (Icons.psychology_alt_outlined, l.aiToolsShort, t.azure, () => showAiToolsSheet(context, _aiCards(context))),
      (Icons.healing, l.toolHeal, t.teal, () => pickAndEditPhoto(context, action: QuickAction.heal)),
      (Icons.dashboard_outlined, l.collage, t.pink, () => context.push('/collage')),
      (Icons.burst_mode_outlined, l.batchEdit, t.indigo, () => context.push('/batch')),
    ];
    final bottom = MediaQuery.paddingOf(context).bottom;
    final projects = ref.watch(recentProjectsProvider).value ?? const <ProjectSummary>[];
    final total = projects.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        slivers: [
          SliverSafeArea(
            bottom: false,
            sliver: SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverToBoxAdapter(child: _topBar(context)),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            sliver: SliverToBoxAdapter(
              child: _Hero(
                onPhoto: () => pickAndEditPhoto(context),
                onVideo: () => pickAndEditVideo(context),
                onCamera: () => openLumoraCamera(context),
              ),
            ),
          ),
          // Smart search: matching tools surface above the project results.
          if (_searching && _search.text.trim().isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 0),
              sliver: SliverToBoxAdapter(child: _ToolSearchRow(query: _search.text.trim(), tools: tools)),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 26, 18, 12),
              sliver: SliverToBoxAdapter(child: SectionTitle(l.quickTools)),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 110,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: tools.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, i) {
                    final (icon, label, color, onTap) = tools[i];
                    return _QuickTool(icon: icon, label: label, color: color, onTap: onTap);
                  },
                ),
              ),
            ),
            // Studio activity: real counters from the project store.
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              sliver: SliverToBoxAdapter(child: _ActivityStrip(projects: projects)),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
              sliver: SliverToBoxAdapter(
                child: SectionTitle(
                  l.recentProjects,
                  trailing: ProjectFilterButton(value: _filter, onChanged: (f) => setState(() => _filter = f)),
                ),
              ),
            ),
          ],
          ProjectsSliver(
            filter: _filter,
            query: _search.text,
            limit: kHomeProjectLimit,
            onEmptyOpen: () => pickAndEditPhoto(context),
          ),
          if (total > kHomeProjectLimit && _search.text.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () => context.go('/projects'),
                    icon: const Icon(Icons.grid_view_rounded, size: 18),
                    label: Text(l.seeAll),
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(child: SizedBox(height: bottom + 24)),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Row(
      children: [
        const AppLogo(size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: FadeThrough(
            child: _searching
                ? TextField(
                    key: const ValueKey('search'),
                    controller: _search,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: l.searchProjects,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  )
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      l.appTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.2),
                    ),
                  ),
          ),
        ),
        LumIconButton(
          icon: _searching ? Icons.close : Icons.search,
          tooltip: _searching ? l.clearSearch : l.search,
          selected: _searching,
          onPressed: _toggleSearch,
        ),
        const SizedBox(width: 8),
        LumIconButton(icon: Icons.settings_outlined, tooltip: l.settings, onPressed: () => context.go('/settings')),
      ],
    );
  }
}

/// The bench: a viewfinder card framing the two primary entry points.
class _Hero extends StatelessWidget {
  const _Hero({required this.onPhoto, required this.onVideo, required this.onCamera});

  final VoidCallback onPhoto;
  final VoidCallback onVideo;
  final VoidCallback onCamera;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Panel(
      radius: 22,
      fill: context.lumora.panelSunken,
      edgeLight: true,
      padding: EdgeInsets.zero,
      child: BracketFrame(
        inset: 12,
        bracketLength: 18,
        thickness: 2,
        child: Row(
          children: [
            Expanded(
              child: _HeroAction(icon: Icons.photo_camera_outlined, label: l.camTitle, index: '01', onTap: onCamera, beam: true),
            ),
            Container(width: 1, height: 96, color: context.lumora.hairline),
            Expanded(child: _HeroAction(icon: Icons.photo_outlined, label: l.editPhoto, index: '02', onTap: onPhoto)),
            Container(width: 1, height: 96, color: context.lumora.hairline),
            Expanded(child: _HeroAction(icon: Icons.videocam_outlined, label: l.editVideo, index: '03', onTap: onVideo)),
          ],
        ),
      ),
    );
  }
}

class _HeroAction extends StatelessWidget {
  const _HeroAction({required this.icon, required this.label, required this.index, required this.onTap, this.beam = false});

  final IconData icon;
  final String label;
  final String index;
  final VoidCallback onTap;
  final bool beam;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: PressScale(
        scale: 0.97,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () {
              Haptics.light();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: beam ? t.lumen.withValues(alpha: 0.14) : t.panelSunken.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: beam ? t.lumen.withValues(alpha: 0.4) : t.hairline),
                        ),
                        child: Icon(icon, color: beam ? t.lumen : t.ink, size: 24),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 26),
                    child: Text(
                      index,
                      style: theme.textTheme.labelMedium?.copyWith(color: t.inkFaint, fontFamily: kLumoraMonoFont),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Smart search row: every quick tool whose label matches the query,
/// shown as bench chips so tools are reachable straight from search.
class _ToolSearchRow extends StatelessWidget {
  const _ToolSearchRow({required this.query, required this.tools});

  final String query;
  final List<(IconData, String, Color, VoidCallback)> tools;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.lumora;
    final theme = Theme.of(context);
    final q = query.toLowerCase();
    final matches = [
      for (final (icon, label, color, onTap) in tools)
        if (label.toLowerCase().contains(q)) (icon, label, color, onTap),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const AccentTick(height: 12, width: 3),
            const SizedBox(width: 7),
            Text(l.searchTools, style: theme.textTheme.labelMedium?.copyWith(color: t.inkMuted)),
          ],
        ),
        const SizedBox(height: 10),
        if (matches.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 10),
            child: Text(l.noMatchingProjects, style: theme.textTheme.bodySmall?.copyWith(color: t.inkFaint)),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (icon, label, color, onTap) in matches)
                Semantics(
                  button: true,
                  label: label,
                  child: PressScale(
                    child: GestureDetector(
                      onTap: onTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: t.isDark ? 0.14 : 0.10),
                          borderRadius: BorderRadius.circular(LumoraTokens.rChip),
                          border: Border.all(color: color.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 15, color: color),
                            const SizedBox(width: 7),
                            Text(label, style: theme.textTheme.labelMedium?.copyWith(color: t.ink)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Compact live counters of the studio: projects, photos, videos.
class _ActivityStrip extends StatelessWidget {
  const _ActivityStrip({required this.projects});

  final List<ProjectSummary> projects;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.lumora;
    if (projects.isEmpty) return const SizedBox.shrink();
    final photos = projects.where((p) => p.kind == ProjectKind.photo).length;
    final videos = projects.where((p) => p.kind == ProjectKind.video).length;
    return Panel(
      radius: LumoraTokens.rPanel,
      child: Row(
        children: [
          Expanded(child: StatTile(value: projects.length, label: l.statProjects, accent: true)),
          Container(width: 1, height: 40, color: t.hairline),
          Expanded(child: StatTile(value: photos, label: l.statPhotos)),
          Container(width: 1, height: 40, color: t.hairline),
          Expanded(child: StatTile(value: videos, label: l.statVideos)),
        ],
      ),
    );
  }
}

class _QuickTool extends StatelessWidget {
  const _QuickTool({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: PressScale(
        scale: 0.93,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Haptics.selection();
            onTap();
          },
          child: SizedBox(
            width: 78,
            child: Column(
              children: [
                ToolOrb(icon: icon, color: color, size: 56),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(height: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
