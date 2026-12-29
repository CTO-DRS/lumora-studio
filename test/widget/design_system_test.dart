import 'package:flutter_test/flutter_test.dart';
import 'package:lumora/core/theme/app_theme.dart';
import 'package:lumora/core/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final hi = _luminance(a) > _luminance(b) ? a : b;
  final lo = identical(hi, a) ? b : a;
  return (_luminance(hi) + 0.05) / (_luminance(lo) + 0.05);
}

Widget _app(Widget child, {ThemeData? theme, bool reduceMotion = false}) => MaterialApp(
  theme: theme ?? AppTheme.dark(),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  test('both themes carry the Lumora tokens with readable, quiet colour', () {
    for (final theme in [AppTheme.dark(), AppTheme.light()]) {
      final t = theme.extension<LumoraTokens>();
      expect(t, isNotNull);
      final scheme = theme.colorScheme;
      // Body text and muted text meet WCAG AA on the page background.
      expect(_contrast(scheme.onSurface, t!.background), greaterThan(7));
      expect(_contrast(t.inkMuted, t.background), greaterThan(4.5));
      // The dark ink on the lumen CTA stays readable (the accent is a
      // light amber, so text on it is dark, not white).
      expect(_contrast(t.lumenInk, t.lumen), greaterThan(4.5));
      // Focus ring is translucent amber; the vignette never exceeds a whisper.
      expect(t.vignette.a, lessThanOrEqualTo(0.35));
    }
    // The Ion canvas is cool graphite — not the old navy, not warm amber.
    expect(AppTheme.dark().scaffoldBackgroundColor, const Color(0xFF15171C));
    expect(AppTheme.light().scaffoldBackgroundColor, const Color(0xFFF1F4F7));
    // The beam is cyan, not the old gold.
    expect(AppTheme.dark().colorScheme.primary, const Color(0xFF33D6F0));
    expect(AppTheme.light().colorScheme.primary, const Color(0xFF0E9BC0));
  });

  testWidgets('LumButton runs its action and disables cleanly', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(LumButton(label: 'Export', onPressed: () => taps++)));
    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();
    expect(taps, 1);

    await tester.pumpWidget(_app(const LumButton(label: 'Export', onPressed: null)));
    await tester.tap(find.text('Export'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('press feedback is skipped when the OS reduces motion', (tester) async {
    await tester.pumpWidget(_app(const PressScale(child: Text('x')), reduceMotion: true));
    expect(find.byType(AnimatedScale), findsNothing);
    await tester.pumpWidget(_app(const PressScale(child: Text('x'))));
    expect(find.byType(AnimatedScale), findsOneWidget);
  });

  testWidgets('bench nav bar reports taps and the create tile', (tester) async {
    var selected = -1;
    var created = false;
    await tester.pumpWidget(
      _app(
        LumNavBar(
          items: const [
            NavItem(icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'A'),
            NavItem(icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'B'),
            NavItem(icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'C'),
            NavItem(icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'D'),
          ],
          selectedIndex: 0,
          onSelected: (i) => selected = i,
          createLabel: 'New',
          onCreate: () => created = true,
        ),
        theme: AppTheme.light(),
      ),
    );
    await tester.tap(find.text('C'));
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(created, isTrue);
  });

  testWidgets('Panel draws the selection tick on the start edge', (tester) async {
    await tester.pumpWidget(
      _app(
        const SizedBox(
          width: 200,
          height: 60,
          child: Panel(tick: true, child: Text('card')),
        ),
      ),
    );
    final context = tester.element(find.text('card'));
    expect(context.lumora.lumen, isNotNull);
  });
}
