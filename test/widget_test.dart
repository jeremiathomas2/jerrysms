import 'package:flutter_test/flutter_test.dart';

import 'package:jeresms/main.dart';
import 'package:jeresms/widgets/glass_card.dart';

void main() {
  testWidgets('JerrySMS boots through onboarding to the main shell',
      (WidgetTester tester) async {
    await tester.pumpWidget(const JerrySmsApp());

    // Splash is shown first while AppData initializes (short branded minimum,
    // no fixed multi-second delay).
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('JerrySMS'), findsOneWidget);

    // Async init + parallel permission probe settle, then fade to Welcome.
    // Use bounded pumps: the splash spinner is intentionally indeterminate.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Get Started'), findsOneWidget);

    // Continue through permissions into the main 5-tab shell.
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Permissions'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    // Onboarding lands directly on the main shell; contact import and the
    // onboarding write continue in the background.
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    // Main shell: bottom navigation tabs are present. Tab labels are also
    // used as screen titles inside the alive IndexedStack children, so
    // scope tab lookups to the glass nav card.
    Finder navTab(String label) => find.descendant(
        of: find.byType(GlassCard), matching: find.text(label));

    expect(find.text('Messages'), findsWidgets);
    expect(navTab('Contacts'), findsOneWidget);
    expect(navTab('Groups'), findsOneWidget);
    expect(navTab('Bulk SMS'), findsOneWidget);
    expect(navTab('Settings'), findsOneWidget);

    // Switching tabs keeps the IndexedStack alive.
    await tester.tap(navTab('Groups'));
    await tester.pumpAndSettle();
    expect(find.text('YOUR GROUPS'), findsOneWidget);
  });
}
