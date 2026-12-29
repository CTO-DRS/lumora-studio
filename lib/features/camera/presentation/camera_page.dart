import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:lumora/core/router/app_router.dart';
import 'package:lumora/core/ui/ui.dart';
import 'package:lumora/core/utils/haptics.dart';
import 'package:lumora/core/utils/l10n_ext.dart';
import 'package:lumora/features/camera/engine/camera_enhance.dart' as cam;
import 'package:lumora/features/photo_editor/domain/histogram.dart';
import 'package:lumora/features/photo_editor/presentation/widgets/finish_panels.dart' show HistogramView;
import 'package:lumora/features/settings/data/settings_controller.dart';
import 'package:lumora/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Lumora Camera: a professional in-app capture screen meant to replace the
/// phone's stock camera app. Manual exposure compensation, native zoom
/// presets, tap-to-focus with a focus ring, thirds grid, timer, flash
/// modes and photo/video modes — every frame is captured at the configured
/// resolution and handed straight to the editor, the scanner or the video
/// editor. Everything stays on the device.
class CameraPage extends ConsumerStatefulWidget {
  const CameraPage({required this.purpose, super.key});

  final CameraPurpose purpose;

  @override
  ConsumerState<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends ConsumerState<CameraPage> with WidgetsBindingObserver {
  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _cameraIndex = 0;
  String? _error;

  FlashMode _flash = FlashMode.auto;
  bool _videoMode = false;
  bool _recording = false;
  bool _grid = true;
  int _timerSeconds = 0; // 0 = off
  int _countdownLeft = 0;

  cam.CameraAspect _aspect = cam.CameraAspect.ratio43;
  double _zoom = 1;
  double? _zoomStart;
  List<double> _zoomStops = const [1];
  double _ev = 0;
  (double, double) _evRange = (-2, 2);

  Offset? _focusPoint;
  Timer? _focusFade;
  String? _lastShotPath;
  Histogram? _lastShotHistogram;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _grid = ref.read(settingsControllerProvider).cameraGrid;
    unawaited(_init(_cameraIndex));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownLeft = 0;
    _focusFade?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller?.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_init(_cameraIndex));
    }
  }

  bool get _supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> _init(int index) async {
    if (!_supported) {
      setState(() => _error = 'unsupported');
      return;
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _error = 'none');
        return;
      }
      _cameras = cameras;
      final preset = switch (ref.read(settingsControllerProvider).cameraResolution) {
        CameraResolution.max => ResolutionPreset.max,
        CameraResolution.ultraHigh => ResolutionPreset.ultraHigh,
        CameraResolution.veryHigh => ResolutionPreset.veryHigh,
        CameraResolution.high => ResolutionPreset.high,
      };
      final description = cameras[index.clamp(0, cameras.length - 1)];
      final controller = CameraController(description, preset, imageFormatGroup: ImageFormatGroup.jpeg);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      final old = _controller;
      setState(() {
        _controller = controller;
        _cameraIndex = index;
        _error = null;
        _zoom = 1;
        _ev = 0;
      });
      await old?.dispose();
      // Zoom stops: ultrawide (when present) → 1× → 2× → capped max.
      final min = await controller.getMinZoomLevel();
      final max = await controller.getMaxZoomLevel();
      final stops = <double>{
        if (min < 0.95) (min * 10).round() / 10,
        1.0,
        if (max >= 2) 2.0,
        if (max > 2.05) (max > 5 ? 5 : max * 10).round() / 10,
      }.toList()
        ..sort();
      final rawLo = await controller.getMinExposureOffset();
      final rawHi = await controller.getMaxExposureOffset();
      final lo = rawLo.isFinite ? rawLo.clamp(-4.0, 0.0) : -2.0;
      final hi = rawHi.isFinite ? rawHi.clamp(0.0, 4.0) : 2.0;
      setState(() {
        _zoomStops = stops.isEmpty ? [1] : stops;
        _evRange = (lo, hi);
      });
    } on CameraException catch (e) {
      setState(() => _error = e.code);
    } on Object {
      setState(() => _error = 'error');
    }
  }

  Future<void> _cycleFlash() async {
    Haptics.selection();
    final next = switch (_flash) {
      FlashMode.auto => FlashMode.always,
      FlashMode.always => FlashMode.off,
      FlashMode.off => FlashMode.torch,
      FlashMode.torch => FlashMode.auto,
    };
    setState(() => _flash = next);
    try {
      await _controller?.setFlashMode(next);
    } on Object {
      // Some lenses ignore flash modes; the chip still shows intent.
    }
  }

  Future<void> _setZoom(double level) async {
    Haptics.selection();
    setState(() => _zoom = level);
    try {
      await _controller?.setZoomLevel(level);
    } on Object {
      // Not all lenses expose zoom.
    }
  }

  Future<void> _setEv(double ev) async {
    setState(() => _ev = ev);
    try {
      await _controller?.setExposureOffset(ev);
    } on Object {
      // Exposure offset is not universal.
    }
  }

  void _focusAt(Offset local) {
    Haptics.selection();
    _focusFade?.cancel();
    setState(() => _focusPoint = local);
    _focusFade = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _focusPoint = null);
    });
    final box = context.findRenderObject()! as RenderBox;
    final size = box.size;
    final point = Offset(local.dx / size.width, local.dy / size.height);
    try {
      _controller?.setFocusPoint(point);
      _controller?.setExposurePoint(point);
    } on Object {
      // Fixed-focus lenses: the ring is feedback only.
    }
  }

  Future<void> _shoot() async {
    if (_saving || _controller == null || !_controller!.value.isInitialized) return;
    if (_timerSeconds > 0 && !_recording) {
      await _countdownTick();
      if (!mounted || _controller == null || !_controller!.value.isInitialized) return;
    }
    Haptics.medium();
    setState(() => _saving = true);
    try {
      if (_videoMode) {
        if (_recording) {
          final file = await _controller!.stopVideoRecording();
          setState(() => _recording = false);
          await _persist(file);
          if (!mounted) return;
          showLumToast(context, context.l10n.camClipSaved, tone: LumToastTone.success);
        } else {
          await _controller!.startVideoRecording();
          setState(() => _recording = true);
        }
        return;
      }
      final shot = await _controller!.takePicture();
      final saved = await _persist(shot);
      if (!mounted) return;
      if (widget.purpose == CameraPurpose.scan) {
        // The scanner awaits this push result and adds the page itself.
        if (mounted) context.pop(saved);
        return;
      }
      await _openReview(saved);
    } on CameraException {
      if (mounted) showLumToast(context, context.l10n.errorGeneric('camera'), tone: LumToastTone.danger);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Isolate entry for the pro finish (quality 96).
  static Uint8List _finishJob(Uint8List bytes) => cam.proFinish(bytes, quality: 96);

  /// Isolate entry for the aspect crop.
  static Uint8List _cropJob((Uint8List, cam.CameraAspect) input) => cam.cropToAspect(input.$1, input.$2);

  /// Post-processes (aspect crop + pro finish) and moves the capture into
  /// the app's camera folder (mirroring to the gallery when asked).
  /// Returns the app-side path.
  Future<String> _persist(XFile file) async {
    final settings = ref.read(settingsControllerProvider);
    var bytes = await file.readAsBytes();
    if (widget.purpose != CameraPurpose.scan) {
      if (_aspect != cam.CameraAspect.ratio43) {
        bytes = await compute(_cropJob, (bytes, _aspect));
      }
      if (settings.cameraProFinish) {
        bytes = await compute(_finishJob, bytes);
      }
    }
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'camera'));
    if (!dir.existsSync()) await dir.create(recursive: true);
    final ext = p.extension(file.path).isEmpty ? '.jpg' : p.extension(file.path);
    final target = File(p.join(dir.path, 'lumora_${DateTime.now().microsecondsSinceEpoch}$ext'));
    await target.writeAsBytes(bytes, flush: true);
    _lastShotPath = target.path;
    _lastShotHistogram = null;
    if (settings.cameraSaveToGallery && target.path.toLowerCase().endsWith('.jpg')) {
      try {
        if (await Gal.requestPermission()) await Gal.putImage(target.path, album: 'Lumora');
      } on Object {
        // Gallery mirroring is best-effort.
      }
    }
    return target.path;
  }

  Future<void> _openReview(String path) async {
    // A real histogram of the captured frame — the pro capture check.
    try {
      final bytes = await File(path).readAsBytes();
      final data = await compute(_histogramData, bytes);
      if (data != null && mounted) {
        setState(() {
          _lastShotHistogram = Histogram.fromRgba(data);
        });
      }
    } on Object {
      // The histogram is a bonus; the review still works without it.
    }
    if (mounted) setState(() {});
  }

  /// Decodes a downscaled RGBA of [bytes] for the histogram (isolate-safe).
  static Uint8List? _histogramData(Uint8List bytes) {
    final image = img.decodeImage(bytes);
    if (image == null) return null;
    final small = img.copyResize(image, width: 256);
    return small.getBytes(order: img.ChannelOrder.rgba);
  }

  Future<void> _countdownTick() async {
    for (var left = _timerSeconds; left > 0; left--) {
      if (!mounted) return;
      setState(() => _countdownLeft = left);
      Haptics.selection();
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    if (mounted) setState(() => _countdownLeft = 0);
  }

  void _cycleTimer() {
    Haptics.selection();
    setState(() => _timerSeconds = switch (_timerSeconds) { 0 => 3, 3 => 10, _ => 0 });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = context.lumora;
    final theme = Theme.of(context);
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    final resolutionLabel = switch (ref.watch(settingsControllerProvider).cameraResolution) {
      CameraResolution.max => 'MAX',
      CameraResolution.ultraHigh => '4K',
      CameraResolution.veryHigh => '1440p',
      CameraResolution.high => '1080p',
    };
    return LumoraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (ready) ...[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _focusAt(d.localPosition),
                onScaleStart: (d) => _zoomStart = _zoom,
                onScaleUpdate: (d) {
                  if (_zoomStart == null) return;
                  final next = (_zoomStart! * d.scale).clamp(_zoomStops.first, _zoomStops.last);
                  setState(() => _zoom = next);
                  _controller?.setZoomLevel(next);
                },
                child: Center(child: CameraPreview(controller)),
              ),
              if (_grid) const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GridPainter()))),
              // Framing mask: darkens everything outside the capture crop.
              if (_aspect != cam.CameraAspect.ratio43)
                Positioned.fill(
                  child: IgnorePointer(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final screenAspect = c.maxWidth / c.maxHeight;
                        double maskH = 0;
                        if (_aspect == cam.CameraAspect.ratio169 && screenAspect > 16 / 9) {
                          maskH = (c.maxHeight - c.maxWidth * 9 / 16) / 2;
                        } else if (_aspect == cam.CameraAspect.ratio11) {
                          final side = c.maxHeight < c.maxWidth ? c.maxHeight : c.maxWidth;
                          maskH = (c.maxHeight - side) / 2;
                        }
                        return Column(
                          children: [
                            if (maskH > 0) Container(height: maskH, color: const Color(0x99000000)),
                            Expanded(child: Container()),
                            if (maskH > 0) Container(height: maskH, color: const Color(0x99000000)),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              if (_focusPoint != null)
                Positioned(
                  left: _focusPoint!.dx - 32,
                  top: _focusPoint!.dy - 32,
                  child: IgnorePointer(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        border: Border.all(color: t.lumen, width: 1.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
            ] else
              _fallback(l, t, theme),
            // Top bench bar.
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                child: Row(
                  children: [
                    LumIconButton(
                      icon: Icons.close,
                      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                      onPressed: () => context.pop(),
                    ),
                    const SizedBox(width: 8),
                    Panel(
                      radius: LumoraTokens.rChip,
                      fill: t.panelRaised.withValues(alpha: 0.8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: Text(
                        'LUMORA · $resolutionLabel',
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: t.lumen,
                          fontFamily: kLumoraMonoFont,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    LumIconButton(icon: _flashIcon, tooltip: l.camFlash, onPressed: ready ? _cycleFlash : null),
                    const SizedBox(width: 6),
                    LumIconButton(
                      icon: Icons.grid_on_outlined,
                      tooltip: l.camGrid,
                      selected: _grid,
                      onPressed: () {
                        Haptics.selection();
                        setState(() => _grid = !_grid);
                        unawaited(ref.read(settingsControllerProvider.notifier).setCamera(grid: _grid));
                      },
                    ),
                    const SizedBox(width: 6),
                    LumIconButton(
                      icon: Icons.auto_fix_high_outlined,
                      tooltip: l.camProFinish,
                      selected: ref.watch(settingsControllerProvider.select((s) => s.cameraProFinish)),
                      onPressed: () {
                        Haptics.selection();
                        final v = !ref.read(settingsControllerProvider).cameraProFinish;
                        unawaited(ref.read(settingsControllerProvider.notifier).setCamera(proFinish: v));
                      },
                    ),
                    const SizedBox(width: 6),
                    _TimerChip(seconds: _timerSeconds, onTap: _cycleTimer),
                  ],
                ),
              ),
            ),
            if (_countdownLeft > 0)
              Center(
                child: Text(
                  _countdownLeft.toString().padLeft(2, '0'),
                  style: theme.textTheme.displayLarge?.copyWith(
                    color: t.lumen,
                    fontFamily: kLumoraMonoFont,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            // Manual exposure rail (end side).
            if (ready)
              PositionedDirectional(
                end: 10,
                bottom: 210,
                child: _EvRail(value: _ev, range: _evRange, onChanged: _setEv),
              ),
            // Zoom presets (start side rail).
            if (ready && _zoomStops.length > 1)
              PositionedDirectional(
                start: 10,
                bottom: 210,
                child: Column(
                  children: [
                    for (final stop in _zoomStops.reversed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: GestureDetector(
                          onTap: () => _setZoom(stop),
                          child: Container(
                            width: 46,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: (_zoom - stop).abs() < 0.06
                                  ? t.lumen.withValues(alpha: 0.2)
                                  : t.panelRaised.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: (_zoom - stop).abs() < 0.06 ? t.lumen : t.hairline),
                            ),
                            child: Text(
                              '${stop.toStringAsFixed(stop == stop.roundToDouble() ? 0 : 1)}×',
                              textDirection: TextDirection.ltr,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: (_zoom - stop).abs() < 0.06 ? t.lumen : t.inkMuted,
                                fontFamily: kLumoraMonoFont,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            // Bottom bench: mode switch, shutter, last shot, flip.
            if (ready)
              SafeArea(
                top: false,
                child: Align(
                  alignment: AlignmentDirectional.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Framing chips: the captured frame matches these.
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final aspect in cam.CameraAspect.values)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                child: GestureDetector(
                                  onTap: () {
                                    Haptics.selection();
                                    setState(() => _aspect = aspect);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _aspect == aspect ? t.lumen.withValues(alpha: 0.16) : t.panelRaised.withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: _aspect == aspect ? t.lumen : t.hairline, width: _aspect == aspect ? 1.4 : 1),
                                    ),
                                    child: Text(
                                      aspect.label,
                                      textDirection: TextDirection.ltr,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: _aspect == aspect ? t.lumen : t.inkMuted,
                                        fontFamily: kLumoraMonoFont,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Panel(
                          radius: LumoraTokens.rChip,
                          fill: t.panelRaised.withValues(alpha: 0.85),
                          padding: const EdgeInsets.all(3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final (mode, label) in [(false, l.camPhoto), (true, l.camVideo)])
                                GestureDetector(
                                  onTap: _recording
                                      ? null
                                      : () {
                                          Haptics.selection();
                                          setState(() => _videoMode = mode);
                                        },
                                  child: AnimatedContainer(
                                    duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: _videoMode == mode ? t.lumen.withValues(alpha: 0.18) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: _videoMode == mode ? t.lumen : t.hairline,
                                        width: _videoMode == mode ? 1.4 : 1,
                                      ),
                                    ),
                                    child: Text(
                                      label,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: _videoMode == mode ? t.lumen : t.inkMuted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: _lastShotPath == null
                                  ? null
                                  : () => unawaited(
                                      context.push('/photo', extra: PhotoEditorArgs(sourcePath: _lastShotPath)),
                                    ),
                              child: Panel(
                                radius: 10,
                                width: 46,
                                height: 46,
                                fill: t.panelRaised,
                                child: _lastShotPath != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(9),
                                        child: Image.file(File(_lastShotPath!), fit: BoxFit.cover, width: 44, height: 44),
                                      )
                                    : Icon(Icons.image_outlined, size: 20, color: t.inkFaint),
                              ),
                            ),
                            const Spacer(),
                            _Shutter(recording: _recording, videoMode: _videoMode, busy: _saving, onTap: _shoot),
                            const Spacer(),
                            LumIconButton(
                              icon: Icons.cameraswitch_outlined,
                              tooltip: l.camSwitch,
                              onPressed: _cameras.length > 1 ? () => unawaited(_init((_cameraIndex + 1) % _cameras.length)) : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // Capture review overlay with a real histogram.
            if (_lastShotHistogram != null && ready && !_recording)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xB3000000),
                  child: SafeArea(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Panel(
                          radius: 22,
                          fill: t.panelRaised,
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  const AccentTick(height: 14),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      l.camCaptured,
                                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_lastShotPath != null)
                                Flexible(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.file(File(_lastShotPath!), fit: BoxFit.contain, height: 220),
                                  ),
                                ),
                              const SizedBox(height: 10),
                              HistogramView(histogram: _lastShotHistogram!),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: LumOutlineButton(
                                      label: l.camRetake,
                                      onPressed: () => setState(() => _lastShotHistogram = null),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: LumButton(
                                      label: l.editPhoto,
                                      onPressed: () {
                                        final path = _lastShotPath;
                                        setState(() => _lastShotHistogram = null);
                                        if (path != null) {
                                          unawaited(context.push('/photo', extra: PhotoEditorArgs(sourcePath: path)));
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  IconData get _flashIcon => switch (_flash) {
    FlashMode.auto => Icons.flash_auto_outlined,
    FlashMode.always => Icons.flash_on_outlined,
    FlashMode.off => Icons.flash_off_outlined,
    FlashMode.torch => Icons.highlight_outlined,
  };

  Widget _fallback(AppLocalizations l, LumoraTokens t, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Panel(
              radius: 24,
              child: BracketFrame(
                inset: 14,
                bracketLength: 20,
                thickness: 2,
                child: Padding(
                  padding: const EdgeInsets.all(30),
                  child: ToolOrb(icon: Icons.photo_camera_outlined, color: t.coral, size: 64),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _error == null ? l.camStarting : l.camUnavailable,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: t.inkMuted),
            ),
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(
                _error == 'none' ? l.camNoCameras : l.camUnavailableBody,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: t.inkFaint),
              ),
            ],
            const SizedBox(height: 20),
            LumOutlineButton(label: l.retry, icon: Icons.refresh, onPressed: () => unawaited(_init(_cameraIndex))),
          ],
        ),
      ),
    );
  }
}

class _TimerChip extends StatelessWidget {
  const _TimerChip({required this.seconds, required this.onTap});

  final int seconds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final theme = Theme.of(context);
    final selected = seconds > 0;
    return Semantics(
      button: true,
      label: context.l10n.camTimer,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: selected ? t.lumen.withValues(alpha: 0.16) : t.panelSunken.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(LumoraTokens.rTile),
            border: Border.all(color: selected ? t.lumen : t.hairline, width: selected ? 1.4 : 1),
          ),
          child: Center(
            child: seconds == 0
                ? Icon(Icons.timer_outlined, size: 19, color: t.ink)
                : Text(
                    seconds == 3 ? '3s' : '10s',
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: t.lumen,
                      fontFamily: kLumoraMonoFont,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Manual exposure rail: a thin bench track with a sun marker; dragging
/// compensates the meter (device limits respected, shown in EV).
class _EvRail extends StatelessWidget {
  const _EvRail({required this.value, required this.range, required this.onChanged});

  final double value;
  final (double, double) range;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    final theme = Theme.of(context);
    final (lo, hi) = range;
    final fraction = hi > lo ? ((value - lo) / (hi - lo)).clamp(0.0, 1.0) : 0.5;
    return Panel(
      radius: 14,
      fill: t.panelRaised.withValues(alpha: 0.8),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      child: SizedBox(
        width: 34,
        height: 168,
        child: Column(
          children: [
            Icon(Icons.wb_sunny_outlined, size: 16, color: t.lumen),
            const SizedBox(height: 4),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final h = c.maxHeight;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragUpdate: (d) {
                      final f = (1 - (d.localPosition.dy / h)).clamp(0.0, 1.0);
                      onChanged(lo + f * (hi - lo));
                    },
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Container(width: 3, height: h, decoration: BoxDecoration(color: t.trackInactive, borderRadius: BorderRadius.circular(2))),
                        Container(
                          width: 3,
                          height: h * fraction,
                          decoration: BoxDecoration(color: t.lumen, borderRadius: BorderRadius.circular(2)),
                        ),
                        Positioned(
                          bottom: (h * fraction).clamp(0.0, h - 8),
                          child: Container(width: 12, height: 12, decoration: BoxDecoration(color: t.lumen, shape: BoxShape.circle)),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${value >= 0 ? '+' : ''}${value.toStringAsFixed(1)}',
              textDirection: TextDirection.ltr,
              style: theme.textTheme.labelSmall?.copyWith(
                color: value != 0 ? t.lumen : t.inkMuted,
                fontFamily: kLumoraMonoFont,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shutter: a double ring that fills beam-cyan while shooting and
/// morphs to a square stop while recording.
class _Shutter extends StatelessWidget {
  const _Shutter({required this.recording, required this.videoMode, required this.busy, required this.onTap});

  final bool recording;
  final bool videoMode;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.lumora;
    return Semantics(
      button: true,
      label: videoMode ? (recording ? context.l10n.pause : context.l10n.play) : context.l10n.camShutter,
      child: PressScale(
        scale: 0.93,
        enabled: !busy,
        child: GestureDetector(
          onTap: busy ? null : onTap,
          child: Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: t.lumen, width: 3.5)),
            padding: const EdgeInsets.all(5),
            child: AnimatedContainer(
              duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                shape: videoMode && !recording ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: videoMode && !recording ? BorderRadius.circular(10) : null,
                color: recording ? t.danger : t.lumen,
              ),
              child: recording
                  ? const SizedBox.expand()
                  : Icon(videoMode ? Icons.videocam : Icons.camera_alt_outlined, color: t.lumenInk, size: 26),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thirds grid overlay.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x2EFFFFFF)
      ..strokeWidth = 1;
    for (final f in [1 / 3, 2 / 3]) {
      canvas.drawLine(Offset(size.width * f, 0), Offset(size.width * f, size.height), paint);
      canvas.drawLine(Offset(0, size.height * f), Offset(size.width, size.height * f), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}
