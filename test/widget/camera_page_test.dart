import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumora/core/router/app_router.dart';
import 'package:lumora/core/ui/ui.dart';
import 'package:lumora/features/camera/presentation/camera_page.dart';
import 'package:lumora/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  // On the test host the camera plugin is missing, so the page must land
  // in its bench fallback instead of crashing.
  testWidgets('camera falls back to the bench empty state without a camera', (tester) async {
    await tester.pumpWidget(_app(const ProviderScope(child: CameraPage(purpose: CameraPurpose.studio))));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
    // The fallback is a bench panel with a retry, not a crash.
    expect(find.byType(BracketFrame), findsOneWidget);
    expect(find.byType(LumOutlineButton), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    // Top bench bar still renders (close + LUMORA chip).
    expect(find.textContaining('LUMORA'), findsOneWidget);
  });

  testWidgets('camera accepts the scan purpose args type', (tester) async {
    // The router passes CameraArgs; ScannerArgs carries the captured file.
    const args = CameraArgs(purpose: CameraPurpose.scan);
    expect(args.purpose, CameraPurpose.scan);
    const scanArgs = ScannerArgs(initialImage: '/tmp/shot.jpg');
    expect(scanArgs.initialImage, '/tmp/shot.jpg');
  });

  testWidgets('zoom and EV controls only render with a live controller', (tester) async {
    await tester.pumpWidget(_app(const ProviderScope(child: CameraPage(purpose: CameraPurpose.video))));
    await tester.pump(const Duration(milliseconds: 400));
    // No controller on the host → no shutter / rails.
    expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
    expect(find.byIcon(Icons.wb_sunny_outlined), findsNothing);
  });
}
