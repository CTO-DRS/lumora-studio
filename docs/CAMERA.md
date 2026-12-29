# Lumora Camera — engineering notes & pro roadmap

> شاشة الكاميرا الاحترافية داخل Lumora. هذه الوثيقة تسجّل ما هو منفّذ اليوم،
> وما هي حدود حزمة `camera` الرسمية، وخارطة الطريق نحو التحكم الكامل.

## What ships today (v3.3–v3.4)

| Capability | Implementation |
|---|---|
| Full-screen viewfinder on the Ion identity | `camera` 0.11.4 (`CameraX` engine on Android) |
| Resolution presets | `MAX / 4K / 1440p / 1080p`, persisted (`cameraResolution`) |
| Manual exposure compensation | `setExposureOffset` within device limits, vertical bench rail, live EV read-out |
| Native zoom presets | Auto-derived from `getMin/MaxZoomLevel` (ultrawide / 1× / 2× / capped max) + pinch |
| Tap-to-focus | `setFocusPoint` + `setExposurePoint` with a focus ring |
| Flash | auto / on / off / torch cycle |
| Thirds grid | overlay, persisted (`cameraGrid`) |
| Timer | 3 s / 10 s with a mono countdown |
| Photo & video modes | morphing shutter; clips hand off to the video editor |
| **Framing** | 4:3 (full sensor) / 16:9 / 1:1 — viewfinder mask + real centred crop at capture |
| **Pro finish** | conservative auto-develop at capture: exposure lift, levels stretch, gray-world WB, vibrance (`proFinishRgba`, unit-tested), persisted (`cameraProFinish`) |
| Capture review | frame + live histogram, retake / edit |
| Hand-off | studio → photo editor; scan → scanner (`ScannerArgs`); video → video editor |
| Privacy | everything under the app's `camera/` folder; gallery mirroring is opt-in |

## Honest limits of the `camera` plugin

The official Flutter camera plugin does **not** expose:
- manual ISO / shutter-speed control,
- RAW (DNG) capture,
- 10-bit HDR capture,
- per-frame sensor access (no computational-photography merging).

Lumora's *pro finish* pass and the full editor pipeline recover most of the
visual benefit on-device after capture, but true manual sensor control needs
native work.

## Phase 3 roadmap (native track)

1. **Android Camera2/CameraX extension** (Kotlin): manual ISO + exposure
   time, RAW/DNG capture, ZSL. Registered through a small MethodChannel that
   the camera page detects and surfaces as a "M" (manual) mode chip.
2. **iOS AVFoundation extension** (Swift): manual ISO/shutter, Apple ProRAW.
3. **Multi-frame noise reduction**: capture 3–5 frames, align + merge on
   isolates (the pixel engine already runs there).
4. **10-bit HDR** when the device reports support.

Each step ships behind a capability check so devices without the extension
keep today's behaviour — no fake controls.
