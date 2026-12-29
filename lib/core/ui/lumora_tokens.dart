import 'package:material_ui/material_ui.dart';

/// The type face used for numeric readouts, counters and technical text.
/// Part of the identity: values behave like lab meters, not prose.
const String kLumoraMonoFont = 'IBMPlexMono';

/// Lumora v3.1 design tokens — the "Ion" identity.
///
/// The chrome is a cool near-neutral graphite so the photo being edited is
/// always the most colourful thing on screen. Colour is earned: a single
/// electric cyan ("the beam") marks everything the system actively works
/// with — the active tool, the primary action, the playhead, the focused
/// field. Everything else stays quiet, layered by matte fills and 1 px
/// hairlines; the canvas carries a faint cyan reactor glow at the top and a
/// soft edge vignette, painted once.
///
/// Read them with `context.lumora`.
@immutable
class LumoraTokens extends ThemeExtension<LumoraTokens> {
  const LumoraTokens({
    required this.brightness,
    required this.background,
    required this.vignette,
    required this.topLight,
    required this.panel,
    required this.panelRaised,
    required this.panelSunken,
    required this.overlay,
    required this.hairline,
    required this.hairlineStrong,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.lumen,
    required this.lumenDeep,
    required this.lumenInk,
    required this.focus,
    required this.danger,
    required this.success,
    required this.info,
    required this.indigo,
    required this.coral,
    required this.mint,
    required this.azure,
    required this.lime,
    required this.pink,
    required this.teal,
    required this.trackInactive,
    this.blurSigma = 20,
  });

  final Brightness brightness;

  // --- Canvas ---------------------------------------------------------------

  /// Page background.
  final Color background;

  /// Edge darkening painted by [LumoraBackground] (dark mode) or a faint
  /// warm shading (light mode). Alpha-only colour.
  final Color vignette;

  /// A faint cyan light across the top of the canvas (the reactor beam).
  /// Alpha-only colour.
  final Color topLight;

  // --- Matte surfaces (layered, opaque) --------------------------------------

  /// Cards, setting groups, list panels.
  final Color panel;

  /// Floating bars, the navigation rail, sheets that hover over content.
  final Color panelRaised;

  /// Sunken wells: input fields, canvas mats, track beds.
  final Color panelSunken;

  /// Sheets, dialogs and menus — near-opaque so text never fights content.
  final Color overlay;

  // --- Hairlines --------------------------------------------------------------

  /// Default 1 px hairline.
  final Color hairline;

  /// Hairline of the selected / active element.
  final Color hairlineStrong;

  // --- Ink ---------------------------------------------------------------------

  /// Primary text and icons.
  final Color ink;

  /// Secondary text and icons.
  final Color inkMuted;

  /// Tertiary text: placeholders, captions, disabled.
  final Color inkFaint;

  // --- Lumen (the single accent) ---------------------------------------------

  /// The electric cyan beam: primary CTA fill, active tool fill, playhead.
  final Color lumen;

  /// Pressed state of [lumen].
  final Color lumenDeep;

  /// Text and icons placed ON the beam fill (deep cool ink).
  final Color lumenInk;

  /// Focus ring / attention border, always translucent.
  final Color focus;

  // --- Signal -------------------------------------------------------------------

  final Color danger;
  final Color success;
  final Color info;

  // --- Tool inks (muted film-emulsion palette) ---------------------------------
  // Each editing tool family owns one ink. Icons sit on tinted tiles.

  final Color indigo;
  final Color coral;
  final Color mint;
  final Color azure;
  final Color lime;
  final Color pink;
  final Color teal;

  final Color trackInactive;
  final double blurSigma;

  bool get isDark => brightness == Brightness.dark;

  /// Tool inks in the canonical rotation used by the AI tool grid.
  List<Color> get accents => [indigo, teal, pink, mint, lime, azure];

  /// Corner radii of the system.
  static const double rCard = 18;
  static const double rPanel = 16;
  static const double rBar = 16;
  static const double rButton = 14;
  static const double rField = 12;
  static const double rChip = 10;
  static const double rSheet = 24;
  static const double rTile = 12;

  static const LumoraTokens dark = LumoraTokens(
    brightness: Brightness.dark,
    background: Color(0xFF15171C),
    vignette: Color(0x52000000),
    topLight: Color(0x0D33D6F0),
    panel: Color(0xFF1E222A),
    panelRaised: Color(0xFF272C36),
    panelSunken: Color(0xFF101318),
    overlay: Color(0xFF20242D),
    hairline: Color(0x14FFFFFF),
    hairlineStrong: Color(0x8C33D6F0),
    ink: Color(0xFFE9EDF3),
    inkMuted: Color(0xFF9EA6B4),
    inkFaint: Color(0xFF6B7382),
    lumen: Color(0xFF33D6F0),
    lumenDeep: Color(0xFF18A9C9),
    lumenInk: Color(0xFF061A20),
    focus: Color(0x6633D6F0),
    danger: Color(0xFFF0564E),
    success: Color(0xFF3ECF8E),
    info: Color(0xFF58A6FF),
    indigo: Color(0xFF8E9BE0),
    coral: Color(0xFFE08258),
    mint: Color(0xFF58C08F),
    azure: Color(0xFF6FA8E8),
    lime: Color(0xFFA3CF62),
    pink: Color(0xFFD97BA4),
    teal: Color(0xFF45B8B0),
    trackInactive: Color(0x24FFFFFF),
  );

  static const LumoraTokens light = LumoraTokens(
    brightness: Brightness.light,
    background: Color(0xFFF1F4F7),
    vignette: Color(0x12101820),
    topLight: Color(0x0533D6F0),
    panel: Color(0xFFFFFFFF),
    panelRaised: Color(0xFFFFFFFF),
    panelSunken: Color(0xFFE9EDF2),
    overlay: Color(0xFFFBFDFE),
    hairline: Color(0x24101418),
    hairlineStrong: Color(0xB30E9BC0),
    ink: Color(0xFF14181E),
    inkMuted: Color(0xFF5E6878),
    inkFaint: Color(0xFF8A93A3),
    lumen: Color(0xFF22B8D8),
    lumenDeep: Color(0xFF0E9BC0),
    lumenInk: Color(0xFF04161C),
    focus: Color(0x660E9BC0),
    danger: Color(0xFFD63B33),
    success: Color(0xFF1FA36A),
    info: Color(0xFF2F6FD0),
    indigo: Color(0xFF6C7FD4),
    coral: Color(0xFFCC6636),
    mint: Color(0xFF2E9E6B),
    azure: Color(0xFF3D82CC),
    lime: Color(0xFF6FA32E),
    pink: Color(0xFFC25886),
    teal: Color(0xFF1F948C),
    trackInactive: Color(0x2A101418),
  );

  @override
  LumoraTokens copyWith() => this;

  @override
  LumoraTokens lerp(covariant LumoraTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return LumoraTokens(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: c(background, other.background),
      vignette: c(vignette, other.vignette),
      topLight: c(topLight, other.topLight),
      panel: c(panel, other.panel),
      panelRaised: c(panelRaised, other.panelRaised),
      panelSunken: c(panelSunken, other.panelSunken),
      overlay: c(overlay, other.overlay),
      hairline: c(hairline, other.hairline),
      hairlineStrong: c(hairlineStrong, other.hairlineStrong),
      ink: c(ink, other.ink),
      inkMuted: c(inkMuted, other.inkMuted),
      inkFaint: c(inkFaint, other.inkFaint),
      lumen: c(lumen, other.lumen),
      lumenDeep: c(lumenDeep, other.lumenDeep),
      lumenInk: c(lumenInk, other.lumenInk),
      focus: c(focus, other.focus),
      danger: c(danger, other.danger),
      success: c(success, other.success),
      info: c(info, other.info),
      indigo: c(indigo, other.indigo),
      coral: c(coral, other.coral),
      mint: c(mint, other.mint),
      azure: c(azure, other.azure),
      lime: c(lime, other.lime),
      pink: c(pink, other.pink),
      teal: c(teal, other.teal),
      trackInactive: c(trackInactive, other.trackInactive),
      blurSigma: blurSigma + (other.blurSigma - blurSigma) * t,
    );
  }
}

extension LumoraTokensX on BuildContext {
  /// The Lumora design tokens of the current theme.
  LumoraTokens get lumora => Theme.of(this).extension<LumoraTokens>() ?? LumoraTokens.dark;

  /// Whether the user asked the OS to reduce motion.
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}

/// Lightens [c] for the pressed / top edge of a surface.
Color lighten(Color c, [double amount = 0.14]) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness + amount).clamp(0, 1)).toColor();
}
