import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumora/core/providers.dart';
import 'package:lumora/core/ui/ui.dart';
import 'package:lumora/core/utils/l10n_ext.dart';
import 'package:lumora/features/ai/domain/model_registry.dart';
import 'package:material_ui/material_ui.dart';

/// Lists every on-device model with download / delete controls, as bench
/// cards: name, mono size · licence, installed tick or live progress.
class ModelsPage extends ConsumerStatefulWidget {
  const ModelsPage({super.key});

  @override
  ConsumerState<ModelsPage> createState() => _ModelsPageState();
}

class _ModelsPageState extends ConsumerState<ModelsPage> {
  final Map<String, double> _progress = {};
  final Map<String, bool> _installed = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final m = ref.read(modelManagerProvider);
    for (final spec in ModelRegistry.all) {
      _installed[spec.id] = await m.isInstalled(spec);
    }
    if (mounted) setState(() {});
  }

  Future<void> _download(ModelSpec spec) async {
    setState(() => _progress[spec.id] = 0);
    try {
      final manager = ref.read(modelManagerProvider);
      await manager.ensure(spec, onProgress: (p) => setState(() => _progress[spec.id] = p.fraction));
      // Fetch the LiteRT sibling too (same opt-in, one tap): NPU/GPU
      // acceleration then needs no second visit to this page. Progress for
      // the sibling rides the same indicator (it is the smaller file).
      final lite = spec.lite;
      if (lite != null && !await manager.isInstalled(lite)) {
        await manager.ensure(lite, onProgress: (p) => setState(() => _progress[spec.id] = 0.9 + 0.1 * p.fraction));
      }
    } on Object catch (e) {
      if (mounted) {
        showLumToast(context, context.l10n.errorGeneric('$e'), tone: LumToastTone.danger);
      }
    } finally {
      _progress.remove(spec.id);
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.lumora;
    final theme = Theme.of(context);
    return LumoraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: LumAppBar(title: Text(l.aiModels)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Panel(
              radius: LumoraTokens.rPanel,
              child: ListTile(
                leading: Icon(Icons.lock_outline, color: t.success),
                title: Text(l.modelsInfo),
              ),
            ),
            const SizedBox(height: 10),
            for (final spec in ModelRegistry.all) ...[
              Panel(
                radius: LumoraTokens.rPanel,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(spec.displayName, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                          ),
                          if (_installed[spec.id] ?? false)
                            Icon(Icons.check_circle, color: t.success, size: 18),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${spec.sizeMb.toStringAsFixed(1)} MB · ${spec.license}',
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: t.inkMuted,
                          fontFamily: kLumoraMonoFont,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_progress.containsKey(spec.id)) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: _progress[spec.id],
                            minHeight: 3,
                            backgroundColor: t.trackInactive,
                            valueColor: AlwaysStoppedAnimation(t.lumen),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l.downloading('${((_progress[spec.id] ?? 0) * 100).round()}'),
                          style: theme.textTheme.labelMedium?.copyWith(color: t.inkMuted),
                        ),
                      ] else
                        Row(
                          children: [
                            if (_installed[spec.id] ?? false) ...[
                              Text(l.installed, style: theme.textTheme.labelMedium?.copyWith(color: t.success)),
                              const Spacer(),
                              LumOutlineButton(
                                label: l.delete,
                                danger: true,
                                height: 38,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                onPressed: () async {
                                  await ref.read(modelManagerProvider).delete(spec);
                                  await _refresh();
                                },
                              ),
                            ] else ...[
                              const Spacer(),
                              LumButton(
                                label: l.downloadModel,
                                icon: Icons.download,
                                height: 38,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                onPressed: () => _download(spec),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
