import 'package:flutter_test/flutter_test.dart';

import 'package:jeresms/main.dart';
import 'package:jeresms/widgets/glass_card.dart';

void main() {
  testWidgets('JerrySMS boots through onboarding to the main shell',
      (WidgetTester tester) async {
    await tester.pumpWidget(const JerrySmsApp());

    // Splash is shown first while AppData initializes.
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('JerrySMS'), findsOneWidget);

    // Splash auto-advances to the welcome screen after ~2.2s.
    await tester.pump(const Duration(milliseconds: 2600));
    // Let the async onboarding-decision (OS permission probe + its
    // 250ms timeout guard) settle, then run the fade transition.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Get Started'), findsOneWidget);

    // Continue through permissions into the main 5-tab shell.
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Permissions'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pump();
    // Permissions now routes through the branded splash (goHome) before
    // landing on Messages; advance past its ~2.2s auto-advance timer.
    await tester.pump(const Duration(milliseconds: 2400));
    await tester.pump(const Duration(milliseconds: 500));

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
