# Screenshots

The PNGs here are rendered from the app's own widgets by the screenshot
harness in `test/screenshots/screenshots_test.dart` (390×844 at 2×) with the
app's own identity fonts (IBM Plex Sans Arabic + IBM Plex Mono). The `design/`
folder keeps the historical v1.2 mockups; the v3 "Light Bench" design reference
lives in [../DESIGN.md](../DESIGN.md).

The harness is skipped in normal test runs. To regenerate:

```bash
# Fonts: the repo's own assets/fonts directory (IBMPlexSansArabic-*.ttf,
# IBMPlexMono-*.ttf)
# Sample photos: thumb0-3.jpg, city.jpg, face.jpg and pt_*.png
LUMORA_SCREENSHOTS=docs/screenshots/out \
LUMORA_FONTS=assets/fonts \
LUMORA_SHOT_ASSETS=/path/to/sample/photos \
flutter test test/screenshots
```

Set `LUMORA_SHOT_LOCALE=en` for English captures (files gain an `_en` suffix
where the Arabic name differs). File names used by the main README:
`home.png`, `photo_editor.png`, `ai_tools.png`, `templates.png`,
`settings.png`, `home_light.png`; extras: `video_editor.png`,
`smart_panel.png`, `ai_panel.png`, `scanner.png`, `collage.png`,
`batch.png`, `onboarding.png`, `home_en.png`, `photo_editor_en.png`.
