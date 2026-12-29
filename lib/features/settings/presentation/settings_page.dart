import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lumora/core/app_info.dart';
import 'package:lumora/core/providers.dart';
import 'package:lumora/core/ui/ui.dart';
import 'package:lumora/core/utils/l10n_ext.dart';
import 'package:lumora/core/utils/storage.dart';
import 'package:lumora/features/photo_editor/engine/image_exporter.dart';
import 'package:lumora/features/settings/data/settings_controller.dart';
import 'package:material_ui/material_ui.dart';

final FutureProvider<(int, int)> _storageProvider = FutureProvider.autoDispose<(int, int)>((ref) async {
  final models = await ref.read(modelManagerProvider).installedBytes();
  return (models, await cacheSize());
});

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsControllerProvider);
    final c = ref.read(settingsControllerProvider.notifier);
    final storage = ref.watch(_storageProvider);
    final l = context.l10n;
    Widget header(String text) => Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 22, 6, 8),
      child: SectionTitle(text),
    );
    // A matte group of settings rows (no blur: it scrolls).
    Widget group(List<Widget> children) => Panel(
      radius: LumoraTokens.rPanel,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: children),
      ),
    );
    final sizes = <int?>[null, 4096, 3000, 2048, 1080];
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: LumAppBar(
        title: Text(l.settings),
        leading: const Padding(padding: EdgeInsetsDirectional.only(start: 2), child: AppLogo(size: 40)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 24),
        children: [
          header(l.appearance),
          group([
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(l.language),
              trailing: DropdownButton<String>(
                value: s.locale?.languageCode ?? 'system',
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(value: 'system', child: Text(l.systemDefault)),
                  const DropdownMenuItem(value: 'en', child: Text('English')),
                  const DropdownMenuItem(value: 'ar', child: Text('العربية')),
                ],
                onChanged: (v) => c.setLocale(v == null || v == 'system' ? null : Locale(v)),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dark_mode_outlined),
              title: Text(l.theme),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(value: ThemeMode.system, label: Text(l.systemDefault)),
                    ButtonSegment(value: ThemeMode.dark, label: Text(l.dark)),
                    ButtonSegment(value: ThemeMode.light, label: Text(l.light)),
                  ],
                  selected: {s.themeMode},
                  onSelectionChanged: (v) => c.setThemeMode(v.first),
                ),
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.vibration),
              title: Text(l.haptics),
              value: s.haptics,
              onChanged: (v) => c.setHaptics(enabled: v),
            ),
          ]),
          header(l.exportDefaults),
          group([
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(l.exportFormat),
              trailing: DropdownButton<ExportFormat>(
                value: s.exportFormat,
                underline: const SizedBox.shrink(),
                items: [
                  for (final f in ExportFormat.values)
                    DropdownMenuItem(value: f, child: Text(f.displayLabel)),
                ],
                onChanged: (v) => c.setExport(format: v),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.high_quality_outlined),
              title: Text('${l.quality}: ${s.exportQuality}'),
              subtitle: Slider(
                value: s.exportQuality.toDouble(),
                min: 50,
                max: 100,
                divisions: 50,
                onChanged: (v) => c.setExport(quality: v.round()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_size_select_large),
              title: Text(l.exportMaxSize),
              trailing: DropdownButton<int?>(
                value: s.exportMaxDimension,
                underline: const SizedBox.shrink(),
                items: [
                  for (final v in sizes)
                    DropdownMenuItem(value: v, child: Text(v == null ? l.fullResolution : '$v px')),
                ],
                onChanged: c.setExportMaxDimension,
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.info_outline),
              title: Text(l.keepExif),
              value: s.keepExif,
              onChanged: (v) => c.setExport(keepExif: v),
            ),
          ]),
          header(l.settingsCamera),
          group([
            ListTile(
              leading: const Icon(Icons.grid_on_outlined),
              title: Text(l.camGrid),
              trailing: Switch(value: s.cameraGrid, onChanged: (v) => c.setCamera(grid: v)),
            ),
            ListTile(
              leading: const Icon(Icons.save_outlined),
              title: Text(l.camSaveShots),
              subtitle: Text(l.camSaveShotsHint),
              trailing: Switch(value: s.cameraSaveToGallery, onChanged: (v) => c.setCamera(saveToGallery: v)),
            ),
            ListTile(
              leading: const Icon(Icons.auto_fix_high_outlined),
              title: Text(l.camProFinish),
              subtitle: Text(l.camProFinishHint),
              trailing: Switch(value: s.cameraProFinish, onChanged: (v) => c.setCamera(proFinish: v)),
            ),
            ListTile(
              leading: const Icon(Icons.high_quality_outlined),
              title: Text(l.camResolution),
              trailing: DropdownButton<CameraResolution>(
                value: s.cameraResolution,
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(value: CameraResolution.max, child: Text(l.camResMax)),
                  const DropdownMenuItem(value: CameraResolution.ultraHigh, child: Text('4K')),
                  const DropdownMenuItem(value: CameraResolution.veryHigh, child: Text('1440p')),
                  const DropdownMenuItem(value: CameraResolution.high, child: Text('1080p')),
                ],
                onChanged: (v) => c.setCamera(resolution: v),
              ),
            ),
          ]),
          header(l.toolAi),
          group([
            SwitchListTile(
              secondary: const Icon(Icons.speed),
              title: Text(l.aiAcceleration),
              subtitle: Text(l.aiAccelerationHint),
              value: s.aiAcceleration,
              onChanged: (v) async {
                await c.setAiAcceleration(enabled: v);
                // Drop the loaded model so the next run uses the new providers.
                await ref.read(inferenceEngineProvider).release();
              },
            ),
          ]),
          header(l.storage),
          group([
            ListTile(
              leading: const Icon(Icons.memory),
              title: Text(l.aiModels),
              subtitle: Text(storage.whenOrNull(data: (v) => formatBytes(v.$1)) ?? '…'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await context.push('/models');
                ref.invalidate(_storageProvider);
              },
            ),
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: Text(l.clearCache),
              subtitle: Text(storage.whenOrNull(data: (v) => formatBytes(v.$2)) ?? '…'),
              onTap: () async {
                final freed = await clearCache();
                ref.invalidate(_storageProvider);
                if (context.mounted) {
                  showLumToast(context, l.cacheCleared(formatBytes(freed)), tone: LumToastTone.success);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: Text(l.errorLog),
              subtitle: Text(l.errorLogSubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/errors'),
            ),
          ]),
          header(l.about),
          group([
            ListTile(
              leading: const Icon(Icons.tips_and_updates_outlined),
              title: Text(l.showTips),
              onTap: () => context.push('/welcome'),
            ),
            AboutListTile(
              icon: const Icon(Icons.favorite_outline),
              applicationName: l.appTitle,
              applicationVersion: kAppVersion,
              aboutBoxChildren: [Text(l.aboutText)],
              child: Text('${l.about} · v$kAppVersion'),
            ),
          ]),
        ],
      ),
    );
  }
}
