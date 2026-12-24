import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:settle_up/widgets/ledger_row.dart';

void main() {
  // An overflowing Row or Column throws in tests, so pumping without an exception is the check.
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('fits a 360 dp phone at ${scale}x text', (tester) async {
      tester.view.physicalSize = const Size(360, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 1200), textScaler: TextScaler.linear(scale)),
          child: Material(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: LedgerRow(
                date: DateTime(2026, 12, 22, 22, 57),
                icon: const SizedBox(width: 40, height: 40),
                title: 'Maximilian paid you',
                note: 'Paid by Maximilian',
                groupName: 'Goa trip',
                amount: const Text('+₹12,40,000.50', maxLines: 1, style: TextStyle(fontSize: 16)),
              ),
            ),
          ),
        ),
      ));
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.text('+₹12,40,000.50')).right, lessThanOrEqualTo(324));
    });
  }
}
