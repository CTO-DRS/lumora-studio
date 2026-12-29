import 'package:lumora/core/ui/lumora_tokens.dart';
import 'package:lumora/core/ui/shapes.dart';
import 'package:material_ui/material_ui.dart';

/// Lumora v3.1 theme — the "Ion" identity.
///
/// Every Material component is tuned from [LumoraTokens] so existing
/// screens inherit the look; custom bench widgets live in `core/ui`.
///
/// Principles:
///  - matte layered surfaces + hairlines, never glass-on-glass or random
///    gradients (blur is earned, on floating bars only);
///  - one accent (lumen amber) for everything the system actively works
///    with; the rest of the chrome stays warm-neutral so photos render true;
///  - IBM Plex Sans Arabic carries both scripts; IBM Plex Mono carries
///    numeric readouts.
abstract final class AppTheme {
  /// Brand accent (the electric cyan beam).
  static const seed = Color(0xFF33D6F0);

  static ThemeData dark() => _build(LumoraTokens.dark);
  static ThemeData light() => _build(LumoraTokens.light);

  static ColorScheme scheme(Brightness b) => b == Brightness.dark ? _darkScheme : _lightScheme;

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF33D6F0),
    onPrimary: Color(0xFF061A20),
    primaryContainer: Color(0xFF0E3A46),
    onPrimaryContainer: Color(0xFFBFF0FA),
    secondary: Color(0xFF6FA8E8),
    onSecondary: Color(0xFF0A1A30),
    secondaryContainer: Color(0xFF1C3050),
    onSecondaryContainer: Color(0xFFCFE3FA),
    tertiary: Color(0xFF58C08F),
    onTertiary: Color(0xFF062014),
    tertiaryContainer: Color(0xFF1C4030),
    onTertiaryContainer: Color(0xFFCFEDDD),
    error: Color(0xFFF0564E),
    onError: Color(0xFF2B0605),
    errorContainer: Color(0xFF4A1512),
    onErrorContainer: Color(0xFFFFD9D6),
    surface: Color(0xFF15171C),
    onSurface: Color(0xFFE9EDF3),
    onSurfaceVariant: Color(0xFF9EA6B4),
    surfaceDim: Color(0xFF101318),
    surfaceBright: Color(0xFF272C36),
    surfaceContainerLowest: Color(0xFF101318),
    surfaceContainerLow: Color(0xFF191D23),
    surfaceContainer: Color(0xFF1E222A),
    surfaceContainerHigh: Color(0xFF242832),
    surfaceContainerHighest: Color(0xFF272C36),
    outline: Color(0xFF4E5563),
    outlineVariant: Color(0x24FFFFFF),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFFE9EDF3),
    onInverseSurface: Color(0xFF1E222A),
    inversePrimary: Color(0xFF0E9BC0),
    surfaceTint: Colors.transparent,
  );

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0E9BC0),
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFCDF1FA),
    onPrimaryContainer: Color(0xFF06303C),
    secondary: Color(0xFF3D82CC),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFD8E7F9),
    onSecondaryContainer: Color(0xFF0C2644),
    tertiary: Color(0xFF2E9E6B),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFD5F0E2),
    onTertiaryContainer: Color(0xFF062014),
    error: Color(0xFFD63B33),
    onError: Colors.white,
    errorContainer: Color(0xFFFFD9D6),
    onErrorContainer: Color(0xFF3A0C09),
    surface: Color(0xFFF1F4F7),
    onSurface: Color(0xFF14181E),
    onSurfaceVariant: Color(0xFF5E6878),
    surfaceDim: Color(0xFFD8DDE3),
    surfaceBright: Color(0xFFFFFFFF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF8FAFC),
    surfaceContainer: Color(0xFFFFFFFF),
    surfaceContainerHigh: Color(0xFFF4F7FA),
    surfaceContainerHighest: Color(0xFFE9EDF2),
    outline: Color(0xFF8892A1),
    outlineVariant: Color(0x24101418),
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: Color(0xFF14181E),
    onInverseSurface: Color(0xFFF4F7FA),
    inversePrimary: Color(0xFF33D6F0),
    surfaceTint: Colors.transparent,
  );

  static ThemeData _build(LumoraTokens t) {
    final scheme = AppTheme.scheme(t.brightness);
    final base = ThemeData(
      colorScheme: scheme,
      brightness: t.brightness,
      fontFamily: 'IBMPlexSansArabic',
    );
    final cta = t.lumen;
    final selectedFill = t.lumen.withValues(alpha: t.isDark ? 0.14 : 0.16);
    final roundedSide = BorderSide(color: t.hairline);
    final radius = BorderRadius.circular(LumoraTokens.rButton);
    final fieldRadius = BorderRadius.circular(LumoraTokens.rField);
    WidgetStateProperty<T> states<T>(T selected, T normal) =>
        WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? selected : normal);

    return base.copyWith(
      scaffoldBackgroundColor: t.background,
      canvasColor: t.background,
      extensions: [t],
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: LumFadeThroughBuilder(),
        TargetPlatform.iOS: LumFadeThroughBuilder(),
        TargetPlatform.linux: LumFadeThroughBuilder(),
        TargetPlatform.macOS: LumFadeThroughBuilder(),
        TargetPlatform.windows: LumFadeThroughBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleMedium?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: t.panel,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LumoraTokens.rCard), side: roundedSide),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: cta,
          foregroundColor: t.lumenInk,
          disabledBackgroundColor: t.lumen.withValues(alpha: 0.4),
          disabledForegroundColor: t.lumenInk.withValues(alpha: 0.55),
          shape: RoundedRectangleBorder(borderRadius: radius),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: roundedSide,
          shape: RoundedRectangleBorder(borderRadius: radius),
          backgroundColor: t.panelSunken.withValues(alpha: 0.5),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.onSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: scheme.onSurface)),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: states(selectedFill, t.panelSunken.withValues(alpha: 0.5)),
          foregroundColor: states(scheme.onSurface, t.inkMuted),
          iconColor: states(t.lumen, t.inkMuted),
          side: WidgetStatePropertyAll(roundedSide),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(LumoraTokens.rField))),
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: t.panelSunken.withValues(alpha: 0.5),
        selectedColor: selectedFill,
        disabledColor: t.panelSunken.withValues(alpha: 0.3),
        side: WidgetStateBorderSide.resolveWith(
          (s) => BorderSide(color: s.contains(WidgetState.selected) ? t.lumen : t.hairline, width: s.contains(WidgetState.selected) ? 1.4 : 1),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LumoraTokens.rChip)),
        showCheckmark: false,
        labelStyle: base.textTheme.labelLarge?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: base.textTheme.labelLarge?.copyWith(color: scheme.onSurface),
        iconTheme: IconThemeData(color: t.lumen, size: 15),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.overlay,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LumoraTokens.rSheet),
          side: roundedSide,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.overlay,
        modalBackgroundColor: t.overlay,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: t.inkFaint,
        dragHandleSize: const Size(40, 4),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(LumoraTokens.rSheet)),
          side: roundedSide,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: t.isDark ? t.panelRaised : const Color(0xFF14181E),
        contentTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: t.isDark ? t.ink : const Color(0xFFF1F4F7),
        ),
        actionTextColor: t.lumen,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: roundedSide),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.overlay,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: roundedSide),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(t.overlay),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: roundedSide),
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: t.hairline,
        labelColor: scheme.onSurface,
        unselectedLabelColor: t.inkMuted,
        labelStyle: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(width: 2.5, color: t.lumen),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
        ),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: states(t.ink, t.inkMuted),
        trackColor: states(cta, t.panelSunken),
        trackOutlineColor: states(Colors.transparent, t.hairline),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: states(cta, Colors.transparent),
        checkColor: WidgetStatePropertyAll(t.lumenInk),
        side: BorderSide(color: scheme.outline, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(fillColor: states(t.lumen, scheme.outline)),
      sliderTheme: base.sliderTheme.copyWith(
        trackHeight: 3,
        showValueIndicator: ShowValueIndicator.onDrag,
        activeTrackColor: t.lumen,
        inactiveTrackColor: t.trackInactive,
        thumbColor: t.lumen,
        overlayColor: t.focus.withValues(alpha: 0.35),
        valueIndicatorColor: t.panelRaised,
        valueIndicatorTextStyle: TextStyle(color: t.ink, fontWeight: FontWeight.w600, fontFamily: kLumoraMonoFont, fontSize: 12),
        trackShape: LumSliderTrackShape(active: t.lumen, inactive: t.trackInactive),
        thumbShape: LumSliderThumbShape(color: t.lumen),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: t.lumen,
        linearTrackColor: t.trackInactive,
        circularTrackColor: t.trackInactive,
        linearMinHeight: 3,
        borderRadius: BorderRadius.circular(2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.panelSunken.withValues(alpha: 0.7),
        border: OutlineInputBorder(borderRadius: fieldRadius, borderSide: roundedSide),
        enabledBorder: OutlineInputBorder(borderRadius: fieldRadius, borderSide: roundedSide),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: t.lumen, width: 1.4),
        ),
        hintStyle: base.textTheme.bodyMedium?.copyWith(color: t.inkFaint),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: t.inkMuted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LumoraTokens.rField)),
      ),
      dividerTheme: DividerThemeData(color: t.hairline, space: 1),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: t.panelRaised, borderRadius: BorderRadius.circular(8), border: Border.all(color: t.hairline)),
        textStyle: base.textTheme.labelSmall?.copyWith(color: t.ink),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(backgroundColor: WidgetStatePropertyAll(t.overlay)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.lumen,
        foregroundColor: t.lumenInk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.panelRaised,
        indicatorColor: selectedFill,
      ),
    );
  }
}

/// Fade-through page transition: the outgoing page fades out while the
/// incoming one fades in from 98.5 % scale. Directionality-agnostic (works
/// identically in RTL), cheap, and distinct from stock slides.
class LumFadeThroughBuilder extends PageTransitionsBuilder {
  const LumFadeThroughBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final inAnim = CurvedAnimation(parent: animation, curve: const Interval(0.25, 1, curve: Curves.easeOut));
    return FadeTransition(
      opacity: inAnim,
      child: ScaleTransition(scale: Tween<double>(begin: 0.985, end: 1).animate(inAnim), child: child),
    );
  }
}
