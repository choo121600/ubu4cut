import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:ubu4cut/main.dart';

void main() {
  testWidgets('App launches and shows home page', (WidgetTester tester) async {
    // Match the portrait kiosk display so the fixed layout doesn't overflow the
    // default 800x600 test surface.
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    // Every route is wrapped in TapGuard, which schedules a short "absorb"
    // timer (BOOTH_TAP_GUARD_MS, default 300ms) in initState. Advance past it
    // so the test doesn't tear down with a pending timer.
    await tester.pump(const Duration(milliseconds: 400));

    // Verify home page content is displayed
    expect(find.text('Choose your mode'), findsOneWidget);
    expect(find.text('1 Cut'), findsOneWidget);
    expect(find.text('4 Cuts'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
  });
}
