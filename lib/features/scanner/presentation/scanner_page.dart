import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lumora/core/providers.dart';
import 'package:lumora/core/router/app_router.dart';
import 'package:lumora/core/ui/ui.dart';
import 'package:lumora/core/utils/haptics.dart';
import 'package:lumora/core/utils/l10n_ext.dart';
import 'package:lumora/features/home/presentation/launchers.dart';
import 'package:lumora/features/photo_editor/domain/edit_state.dart';
import 'package:lumora/features/photo_editor/engine/photo_renderer.dart';
import 'package:lumora/features/photo_editor/engine/pixel_ops.dart';
import 'package:lumora/features/scanner/data/scanner_service.dart';
import 'package:lumora/features/scanner/domain/document_geometry.dart';
import 'package:lumora/features/scanner/domain/pdf_writer.dart';
import 'package:lumora/features/scanner/domain/scan_filters.dart';
import 'package:lumora/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

final Provider<ScannerService> scannerServiceProvider = Provider<ScannerService>((_) => ScannerService());

String scanFilterLabel(AppLocalizations l, ScanFilter f) => switch (f) {
  ScanFilter.original => l.scanOriginal,
  ScanFilter.magicColor => l.scanMagic,
  ScanFilter.noShadow => l.scanNoShadow,
  ScanFilter.grayscale => l.scanGray,
  ScanFilter.blackWhite => l.scanBw,
};

/// Document scanner: capture or pick pages, auto-detect edges, adjust the
/// corners, flatten, clean up and export a multi-page PDF.
class ScannerPage extends ConsumerStatefulWidget {
  const ScannerPage({super.key, this.initialImage});

  /// An image captured by Lumora Camera, added as the first page.
  final String? initialImage;

  @override
  ConsumerState<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends ConsumerState<ScannerPage> {
  final List<ScanPage> _pages = [];
  final Map<String, Rgba> _proxies = {};
  final Map<String, ui.Image> _proxyImages = {};
  final Map<String, ui.Image> _previews = {};
  int _current = 0;
  bool _showResult = false;
  bool _busy = false;
  double? _progress;
  Timer? _previewDebounce;
  static const _uuid = Uuid();

  ScannerService get _service => ref.read(scannerServiceProvider);

  @override
  void initState() {
    super.initState();
    final initial = widget.initialImage;
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_addFromPath(initial)));
    }
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    for (final i in [..._proxyImages.values, ..._previews.values]) {
      i.dispose();
    }
    super.dispose();
  }

  ScanPage? get _page => _pages.isEmpty ? null : _pages[_current.clamp(0, _pages.length - 1)];

  /// Capture a page with Lumora Camera (mobile) or the system picker
  /// (desktop / web), then run detection on it.
  Future<void> _capture() async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      final path = await openLumoraCamera(context, purpose: CameraPurpose.scan);
      if (path != null && mounted) await _addFromPaths([path]);
      return;
    }
    await _add(ImageSource.camera);
  }

  Future<void> _add(ImageSource source) async {
    final picker = ImagePicker();
    final files = source == ImageSource.camera
        ? [?(await picker.pickImage(source: ImageSource.camera))]
        : await picker.pickMultiImage();
    if (files.isEmpty) return;
    await _addFromPaths([for (final f in files) f.path]);
  }

  /// Adds already-captured files (gallery picks or a Lumora Camera shot).
  Future<void> _addFromPaths(List<String> paths) async {
    if (paths.isEmpty) return;
    setState(() => _busy = true);
    try {
      for (final path in paths) {
        await _addFromPath(path);
      }
      _current = _pages.length - 1;
      Haptics.light();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    _schedulePreview();
  }

  Future<void> _addFromPath(String path) async {
    final proxy = await _service.loadProxy(path);
    final detected = await _service.detect(proxy);
    final page = ScanPage(id: _uuid.v4(), sourcePath: path, quad: detected.quad, confidence: detected.confidence);
    _proxies[page.id] = proxy;
    _proxyImages[page.id] = await imageFromRgba(proxy.data, proxy.width, proxy.height);
    _pages.add(page);
  }

  void _update(ScanPage page) {
    final i = _pages.indexWhere((p) => p.id == page.id);
    if (i < 0) return;
    setState(() => _pages[i] = page);
    _schedulePreview();
  }

  void _schedulePreview() {
    _previewDebounce?.cancel();
    _previewDebounce = Timer(const Duration(milliseconds: 250), () async {
      final page = _page;
      if (page == null) return;
      final proxy = _proxies[page.id];
      if (proxy == null) return;
      final out = await _service.preview(proxy, page);
      final image = await imageFromRgba(out.data, out.width, out.height);
      if (!mounted) {
        image.dispose();
        return;
      }
      final old = _previews[page.id];
      setState(() => _previews[page.id] = image);
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    });
  }

  Future<void> _redetect() async {
    final page = _page;
    final proxy = page == null ? null : _proxies[page.id];
    if (page == null || proxy == null) return;
    final d = await _service.detect(proxy);
    _update(page.copyWith(quad: d.quad));
  }

  Future<List<ProcessedPage>> _processAll() async {
    final out = <ProcessedPage>[];
    for (var i = 0; i < _pages.length; i++) {
      setState(() => _progress = i / _pages.length);
      out.add(await _service.process(_pages[i]));
    }
    return out;
  }

  /// Saves the first processed page as a photo project, so the scan lands
  /// in Projects and can be finished in the editor.
  Future<void> _saveScanProject(List<ProcessedPage> processed) async {
    if (processed.isEmpty || !mounted) return;
    final repo = ref.read(projectRepositoryProvider);
    await repo.savePhoto(id: repo.newId(), sourcePath: processed.first.path, state: EditState.initial);
    if (!mounted) return;
    showLumToast(context, context.l10n.scanSavedProject, tone: LumToastTone.success);
  }

  /// The redesigned export sheet: format cards, page-size chips, live
  /// summary — one designed surface instead of four list tiles.
  Future<void> _export() async {
    final l = context.l10n;
    final choice = await showModalBottomSheet<(String, PdfPageSize)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: _ScanExportSheet(pages: _pages.length),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() {
      _busy = true;
      _progress = 0;
    });
    try {
      final processed = await _processAll();
      if (choice.$1 == 'pdf') {
        final now = DateTime.now();
        final stamp =
            '${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
        final pdf = await _service.buildPdf(processed, size: choice.$2, name: 'Lumora_Scan_$stamp');
        Haptics.medium();
        await SharePlus.instance.share(ShareParams(files: [XFile(pdf.path, mimeType: 'application/pdf')]));
      } else {
        if (await Gal.requestPermission()) {
          for (final p in processed) {
            await Gal.putImage(p.path, album: 'Lumora');
          }
        }
        Haptics.medium();
        if (mounted) {
          showLumToast(
            context,
            l.exported,
            tone: LumToastTone.success,
            action: SnackBarAction(label: l.scanSaveProject, onPressed: () => _saveScanProject(processed)),
          );
        }
      }
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.errorGeneric('$e'))));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final page = _page;
    return LumoraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: LumAppBar(
          title: Text(l.scanDocument),
          actions: [
            if (_pages.isNotEmpty)
              LumButton.small(onPressed: _busy ? null : _export, icon: Icons.ios_share, label: l.export),
          ],
        ),
        body: Stack(
          children: [
            if (page == null) _empty(l) else _editor(l, page),
            if (_busy)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black45,
                  child: Center(child: CircularProgressIndicator(value: _progress)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _empty(AppLocalizations l) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Panel(
            radius: 24,
            fill: context.lumora.panel,
            padding: const EdgeInsets.all(0),
            child: BracketFrame(
              inset: 14,
              bracketLength: 20,
              thickness: 2,
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: ToolOrb(icon: Icons.document_scanner_outlined, color: context.lumora.lime, size: 64),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(l.scanIntro, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          LumButton(onPressed: _capture, icon: Icons.photo_camera_outlined, label: l.scanCamera),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _add(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(l.scanGallery),
          ),
        ],
      ),
    ),
  );

  Widget _editor(AppLocalizations l, ScanPage page) {
    final proxyImage = _proxyImages[page.id];
    final preview = _previews[page.id];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.crop_free), label: Text(l.scanCorners)),
              ButtonSegment(value: true, icon: const Icon(Icons.description_outlined), label: Text(l.scanResult)),
            ],
            selected: {_showResult},
            onSelectionChanged: (v) => setState(() => _showResult = v.first),
          ),
        ),
        if (!_showResult && page.confidence < 0.45)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(l.scanAdjustHint, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Stack(
              children: [
                if (_showResult)
                  (preview == null
                      ? const Center(child: CircularProgressIndicator())
                      : Center(child: RawImage(image: preview, fit: BoxFit.contain)))
                else if (proxyImage == null)
                  const SizedBox.shrink()
                else
                  CornerEditor(
                    image: proxyImage,
                    quad: page.quad,
                    onChanged: (q) => _update(page.copyWith(quad: q)),
                  ),
                if (!_showResult)
                  PositionedDirectional(
                    top: 0,
                    start: 0,
                    child: _confidenceChip(page.confidence),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final f in ScanFilter.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(scanFilterLabel(l, f)),
                    selected: page.filter == f,
                    onSelected: (_) {
                      Haptics.selection();
                      setState(() => _showResult = true);
                      _update(page.copyWith(filter: f));
                    },
                  ),
                ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            LumIconButton(icon: Icons.auto_fix_high, tooltip: l.scanAutoDetect, onPressed: _redetect),
            LumIconButton(
              icon: Icons.fullscreen,
              tooltip: l.scanFullFrame,
              onPressed: () => _update(page.copyWith(quad: Quad.full)),
            ),
            LumIconButton(
              icon: Icons.rotate_90_degrees_cw_outlined,
              tooltip: l.rotate,
              onPressed: () => _update(page.copyWith(quarterTurns: (page.quarterTurns + 1) % 4)),
            ),
            LumIconButton(
              icon: Icons.delete_outline,
              tooltip: l.delete,
              onPressed: () => setState(() {
                _pages.removeAt(_current);
                _current = (_current - 1).clamp(0, _pages.length);
                _schedulePreview();
              }),
            ),
          ],
        ),
        SafeArea(
          top: false,
          child: SizedBox(
            height: 92,
            child: Row(
              children: [
                Expanded(
                  child: ReorderableListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    itemCount: _pages.length,
                    onReorderItem: (from, to) => setState(() {
                      final p = _pages.removeAt(from);
                      _pages.insert(to, p);
                      _current = _pages.indexOf(p);
                    }),
                    itemBuilder: (context, i) {
                      final pg = _pages[i];
                      final thumb = _previews[pg.id] ?? _proxyImages[pg.id];
                      final t = context.lumora;
                      final current = i == _current;
                      return Padding(
                        key: ValueKey(pg.id),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _current = i);
                            _schedulePreview();
                          },
                          child: SizedBox(
                            width: 64,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  height: 74,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: current ? t.lumen : t.hairline,
                                      width: current ? 1.6 : 1,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        if (thumb != null) RawImage(image: thumb, fit: BoxFit.cover),
                                        if (current)
                                          const PositionedDirectional(
                                            top: 4,
                                            start: 4,
                                            child: AccentTick(width: 2.5, height: 12),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                PositionedDirectional(
                                  bottom: -2,
                                  end: 0,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: t.panelRaised,
                                      borderRadius: BorderRadius.circular(7),
                                      border: Border.all(color: t.hairline),
                                    ),
                                    child: Text(
                                      (i + 1).toString().padLeft(2, '0'),
                                      textDirection: TextDirection.ltr,
                                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                        color: current ? t.lumen : t.inkMuted,
                                        fontFamily: kLumoraMonoFont,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ),
                                PositionedDirectional(
                                  top: -4,
                                  end: -4,
                                  child: GestureDetector(
                                    onTap: () => setState(() {
                                      _pages.removeAt(i);
                                      _current = _current.clamp(0, _pages.length - 1);
                                      if (_pages.isEmpty) _current = 0;
                                      _schedulePreview();
                                    }),
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: t.panelRaised,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: t.hairline),
                                      ),
                                      child: Icon(Icons.close, size: 12, color: t.inkMuted),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 2),
                Panel(
                  radius: 10,
                  width: 64,
                  height: 74,
                  fill: context.lumora.panelSunken,
                  child: BracketFrame(
                    inset: 7,
                    bracketLength: 9,
                    thickness: 1.6,
                    child: InkWell(
                      onTap: () => _add(ImageSource.camera),
                      child: Center(
                        child: Icon(Icons.add_a_photo_outlined, size: 22, color: context.lumora.inkMuted),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                LumIconButton(
                  icon: Icons.add_photo_alternate_outlined,
                  tooltip: l.scanGallery,
                  onPressed: () => _add(ImageSource.gallery),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Live detection-quality chip: a signal dot + mono percentage, coloured
/// by threshold so the user learns what "good enough" looks like.
Widget _confidenceChip(double confidence) {
  return Builder(
    builder: (context) {
      final t = context.lumora;
      final theme = Theme.of(context);
      final color = confidence >= 0.7 ? t.success : confidence >= 0.45 ? t.info : t.danger;
      return Panel(
        radius: LumoraTokens.rChip,
        fill: t.panelRaised.withValues(alpha: 0.92),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
            Text(
              context.l10n.scanDetection,
              style: theme.textTheme.labelSmall?.copyWith(color: t.inkMuted),
            ),
            const SizedBox(width: 6),
            Text(
              '${(confidence * 100).round()}%',
              textDirection: TextDirection.ltr,
              style: theme.textTheme.labelSmall?.copyWith(
                color: t.ink,
                fontFamily: kLumoraMonoFont,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// The scan export sheet: format cards (PDF / JPG), page-size chips for the
/// PDF, a live page summary and the on-device hint — one designed surface.
class _ScanExportSheet extends StatefulWidget {
  const _ScanExportSheet({required this.pages});

  final int pages;

  @override
  State<_ScanExportSheet> createState() => _ScanExportSheetState();
}

class _ScanExportSheetState extends State<_ScanExportSheet> {
  bool _pdf = true;
  PdfPageSize _size = PdfPageSize.a4;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.lumora;
    final theme = Theme.of(context);
    Widget card(bool pdf, IconData icon, String title, String sub) {
      final selected = _pdf == pdf;
      return Expanded(
        child: PressScale(
          child: GestureDetector(
            onTap: () {
              Haptics.selection();
              setState(() => _pdf = pdf);
            },
            child: Panel(
              radius: LumoraTokens.rPanel,
              active: selected,
              tick: selected,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 22, color: selected ? t.lumen : t.inkMuted),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(sub, style: theme.textTheme.bodySmall?.copyWith(color: t.inkMuted)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LumSheetHeader(
            title: l.scanExportTitle,
            subtitle: '${widget.pages.toString().padLeft(2, '0')} ${l.scanPages}',
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              card(true, Icons.picture_as_pdf_outlined, l.scanFormatPdf, 'A4 · Letter · Fit'),
              const SizedBox(width: 10),
              card(false, Icons.photo_library_outlined, l.scanFormatJpg, l.scanSaveImages),
            ],
          ),
          if (_pdf) ...[
            const SizedBox(height: 12),
            Text(l.exportSize, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final (size, label) in [
                  (PdfPageSize.a4, 'A4'),
                  (PdfPageSize.letter, 'Letter'),
                  (PdfPageSize.fit, l.scanFitPage),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _size == size,
                    onSelected: (_) {
                      Haptics.selection();
                      setState(() => _size = size);
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              StatTile(value: widget.pages, label: l.scanPages, accent: true),
              Container(width: 1, height: 34, color: t.hairline),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 14),
                  child: Text(
                    l.scanExportHint,
                    style: theme.textTheme.bodySmall?.copyWith(color: t.inkMuted, height: 1.4),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: LumButton(
              label: l.export,
              icon: Icons.ios_share,
              onPressed: () => Navigator.pop(
                c(context),
                _pdf ? ('pdf', _size) : ('jpg', PdfPageSize.a4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  BuildContext c(BuildContext context) => context;
}

/// Shows [image] with four draggable corner handles (normalised [quad])
/// and a magnifier while dragging.
class CornerEditor extends StatefulWidget {
  const CornerEditor({required this.image, required this.quad, required this.onChanged, super.key});

  final ui.Image image;
  final Quad quad;
  final ValueChanged<Quad> onChanged;

  @override
  State<CornerEditor> createState() => _CornerEditorState();
}

class _CornerEditorState extends State<CornerEditor> {
  int? _active;
  Offset? _finger;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return LayoutBuilder(
      builder: (context, c) {
        final img = widget.image;
        final k = (c.maxWidth / img.width) < (c.maxHeight / img.height)
            ? c.maxWidth / img.width
            : c.maxHeight / img.height;
        final size = Size(img.width * k, img.height * k);
        final origin = Offset((c.maxWidth - size.width) / 2, (c.maxHeight - size.height) / 2);
        Offset toScreen(Pt p) => origin + Offset(p.x * size.width, p.y * size.height);
        final names = [l.cornerTopLeft, l.cornerTopRight, l.cornerBottomRight, l.cornerBottomLeft];
        return GestureDetector(
          onPanStart: (d) {
            var best = -1;
            var bestD = 48.0;
            for (var i = 0; i < 4; i++) {
              final dist = (toScreen(widget.quad.points[i]) - d.localPosition).distance;
              if (dist < bestD) {
                bestD = dist;
                best = i;
              }
            }
            if (best >= 0) {
              Haptics.selection();
              setState(() {
                _active = best;
                _finger = d.localPosition;
              });
            }
          },
          onPanUpdate: (d) {
            final i = _active;
            if (i == null) return;
            final local = d.localPosition - origin;
            final p = Pt((local.dx / size.width).clamp(0.0, 1.0), (local.dy / size.height).clamp(0.0, 1.0));
            setState(() => _finger = d.localPosition);
            widget.onChanged(widget.quad.withPoint(i, p));
          },
          onPanEnd: (_) => setState(() {
            _active = null;
            _finger = null;
          }),
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: origin & size,
                child: RawImage(image: img, fit: BoxFit.fill),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _QuadPainter(
                    [for (final p in widget.quad.points) toScreen(p)],
                    Theme.of(context).colorScheme.primary,
                    _active,
                  ),
                ),
              ),
              for (var i = 0; i < 4; i++)
                Positioned(
                  left: toScreen(widget.quad.points[i]).dx - 24,
                  top: toScreen(widget.quad.points[i]).dy - 24,
                  width: 48,
                  height: 48,
                  child: Semantics(label: names[i], slider: true, child: const SizedBox.expand()),
                ),
              if (_finger != null)
                Positioned(
                  left: (_finger!.dx - 60).clamp(0, c.maxWidth - 120),
                  top: (_finger!.dy - 150).clamp(0, c.maxHeight - 120),
                  child: RawMagnifier(
                    size: const Size(120, 120),
                    magnificationScale: 2,
                    focalPointOffset: Offset(
                      _finger!.dx - ((_finger!.dx - 60).clamp(0, c.maxWidth - 120) + 60),
                      _finger!.dy - ((_finger!.dy - 150).clamp(0, c.maxHeight - 120) + 60),
                    ),
                    decoration: const MagnifierDecoration(
                      shape: CircleBorder(side: BorderSide(color: Colors.white, width: 2)),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter(this.points, this.color, this.active);
  final List<Offset> points;
  final Color color;
  final int? active;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addPolygon(points, true);
    canvas
      ..drawPath(
        Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), path),
        Paint()..color = const Color(0x66000000),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
    for (var i = 0; i < points.length; i++) {
      canvas
        ..drawCircle(points[i], i == active ? 14 : 11, Paint()..color = color.withValues(alpha: 0.35))
        ..drawCircle(
          points[i],
          i == active ? 14 : 11,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = color,
        );
    }
  }

  @override
  bool shouldRepaint(_QuadPainter old) => true;
}
