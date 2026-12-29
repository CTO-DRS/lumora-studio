# Lumora Design Language — "Ion"

> لغة تصميم Lumora — «الأيون». هذه الوثيقة هي المرجع الرسمي للهوية البصرية للتطبيق: الألوان، الأسطح، الطباعة، الأيقونات، الحركة، ومكوّنات النظام. أي شاشة جديدة تُبنى من هذه الرموز في `lib/core/ui`.

Lumora is a studio for light: the app exists so a photo can be pushed, pulled and finished. The design language is built like a modern instrument panel — **cool near-neutral graphite so the image is always the most colourful thing on screen, and one electric cyan "beam" marking everything the system is actively doing.**

## 1. Core ideas

1. **Chromatic neutrality.** Surfaces are cool graphite — enough depth to give identity, too little tint to bias colour judgement while editing. No coloured surfaces, no tinted glass.
2. **Colour is earned.** One accent — **the beam** (electric cyan) — is the only chrome colour allowed to lead. It marks: primary CTA, the active tool, the playhead, the focused field, selection ticks. Everything else is ink on layered matte panels.
3. **Hairlines over glass.** Depth comes from layered solid fills separated by 1 px hairlines (four-level surface stack), never from frosted transparency everywhere. Blur is *earned*: only two places — the bottom navigation and the editors' floating tool rails — genuinely float over content.
4. **The index tick.** Selection is a 3 px amber bar on the *start* edge (RTL-aware) of the selected item — the contact-sheet index mark. It appears in lists, nav, chips and panels; gradients and glows never mark selection.
5. **Viewfinder brackets.** Camera-context surfaces (Home hero, scanner/collage empty states, onboarding plates) are framed by corner brackets. This is the app's signature motif — used sparingly, never decoratively.
6. **Lab meters.** All numeric readouts (slider values, timecodes, indexes, download sizes) use IBM Plex Mono with tabular figures, so values read like instruments, not prose.

## 2. Tokens (`lib/core/ui/lumora_tokens.dart`)

### Dark (default) — "the bench"

| Role | Token | Value | Notes |
|---|---|---|---|
| Page base | `background` | `#15171C` | cool near-black |
| Panel | `panel` | `#1E222A` | cards, groups |
| Raised | `panelRaised` | `#272C36` | bars, nav, editors' chrome |
| Sunken | `panelSunken` | `#101318` | wells, inputs, canvas mat |
| Overlay | `overlay` | `#20242D` | sheets, dialogs, menus |
| Hairline | `hairline` | white @ 8 % | default 1 px border |
| Active hairline | `hairlineStrong` | beam @ 55 % | selected borders |
| Ink | `ink` / `inkMuted` / `inkFaint` | `#E9EDF3` / `#9EA6B4` / `#6B7382` | AA-checked |
| Accent | `lumen` / `lumenDeep` / `lumenInk` | `#33D6F0` / `#18A9C9` / `#061A20` | dark ink ON beam (contrast ≈ 10:1) |
| Focus | `focus` | beam @ 40 % | rings, attention borders |
| Signals | `danger`/`success`/`info` | `#F0564E` / `#3ECF8E` / `#58A6FF` | modern set |
| Tool inks | `indigo coral mint azure lime pink teal` | muted modern palette | tool identity, never state |

### Light — "lab paper"

Base `#F1F4F7`, panel `#FFFFFF`, ink `#14181E`. The beam deepens to `#22B8D8` on paper; its companion ink stays dark in both modes.

### Radii
`rCard 18 · rPanel 16 · rBar 16 · rButton 14 · rField 12 · rChip 10 · rSheet 24 · rTile 12`. Buttons are **not** stadium pills; the rounded-rectangle with generous-but-controlled corners is part of the handwriting.

## 3. Typography

| Face | Use |
|---|---|
| **IBM Plex Sans Arabic** (400/500/600/700) | Everything — it carries Latin and Arabic with consistent metrics, full RTL shaping |
| **IBM Plex Mono** (400/500) | Numeric readouts, timecodes, indexes (`kLumoraMonoFont`) |

Hierarchy: display/headline for screen titles is used rarely; the app speaks at `titleMedium` (bar titles, 16/600), `titleSmall` (card titles), `bodyMedium` for content, `labelSmall/Medium` for chrome. Weight and ink level (not size alone) carry hierarchy; letterspacing stays ≥ 0 except display.

## 4. Components (`lib/core/ui`)

| Component | Replaces | Notes |
|---|---|---|
| `Panel` | GlassContainer | matte surface + hairline; `blur` earned; `tick` adds the selection mark; `edgeLight` adds a 1 px inner top light |
| `LumSheetHeader` / `LumCountHeader` | — | one header for every bottom sheet; mono counters |
| `showLumToast` / `Skeleton` / `SkeletonTile` | bare SnackBar / spinners | tone toasts + layout-preserving loaders |
| `StatTile` | — | lab-meter counters (home activity strip) |
| `AccentTick` | — | the index mark (also standalone) |
| `BracketFrame` | — | viewfinder corner brackets (hero/camera contexts) |
| `LumoraBackground` | — | base + faint cyan beam (top) + edge vignette; painted once, cached |
| `LumButton` / `LumOutlineButton` | GlowButton | solid amber / hairline outline; `.small` for bars |
| `LumIconButton` | GlassIconButton | rounded-square hairline button; selected = amber border |
| `ToolOrb` | GlowIconOrb | rounded-square tool tile: muted ink tint + ink icon; selected = amber |
| `ToolTile` | GlassToolTile | editor tool-rail tile |
| `LumNavBar` / `NavItem` | GlassNavBar | floating blurred bench bar + raised Create tile; tick on selected tab |
| `LumAppBar` | GlassAppBar | flat bar with hairline rule |
| `LumChip` | GlassChip | quiet hairline tag |
| `SectionTitle` | — | amber dash + title |
| `LumSliderTrackShape` / `LumSliderThumbShape` | GlowSlider* | 3 px track, solid thumb, bipolar origin tick |
| `FadeThrough` | — | standard content swap transition |
| `PressScale` | — | 0.965 press feedback, skipped on reduce-motion |

Material components are tuned in `lib/core/theme/app_theme.dart` from the same tokens.

## 5. Motion

- **Press:** scale 0.965, 100 ms, ease-out.
- **Selection:** nav indicator slides 240 ms `easeOutCubic`; ticks appear instantly (selection is informational, not celebratory).
- **Pages:** fade-through (fade-in from 98.5 % scale, 220 ms) — directionality-agnostic, calm.
- **Content swaps:** `FadeThrough` 200 ms.
- All motion honours the OS reduce-motion setting.

## 6. RTL & bilingual rules

- Every positional widget uses `PositionedDirectional` / `EdgeInsetsDirectional`; nothing hard-codes LTR except *physical* content: watermark anchor grid, error-log text, file sizes.
- The index tick sits on the start edge in both directions.
- Arabic and English ship from one token set; both locales are tested (`test/widget/shell_nav_test.dart` runs an Arabic flow).

## 7. Accessibility

- Text/background contrast: ink ≥ 13:1, muted ≥ 6:1 (dark), both AA/AAA.
- CTA text on the beam ≥ 8:1 in both themes (dark ink, never white-on-cyan).
- Focus/selection never relies on colour alone: tick + border weight + label weight change together.
- All icon-only controls expose `Semantics` labels and tooltips.

## 8. What is banned (the anti-template rules)

- Frosted glass on scrolling lists; more than two blurred surfaces per screen.
- Random multi-colour gradients; glow shadows on resting elements.
- Gradient-bordered "AI-looking" cards; identical cards without functional reason.
- Stadium pills for every button; oversized buttons without purpose.
- Decorative elements that carry no state, action or information.
