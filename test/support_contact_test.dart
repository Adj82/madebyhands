import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/core/constants/support_contact.dart';
import 'package:madebyhands/features/buyer/presentation/pages/about_madebyhands_page.dart';

void main() {
  test('the official address is contact@madebyhands.shop', () {
    expect(supportEmail, 'contact@madebyhands.shop');
  });

  testWidgets('the About page shows the address and copies it when no mail app opens', (
    tester,
  ) async {
    String? copied;
    final previousLauncher = supportMailLauncher;
    supportMailLauncher = (_) async => false;
    addTearDown(() => supportMailLauncher = previousLauncher);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: AboutMadeByHandsPage()));
    await tester.scrollUntilVisible(find.text(supportEmail), 200);
    await tester.tap(find.text(supportEmail));
    await tester.pumpAndSettle();

    expect(copied, supportEmail);
    expect(find.textContaining('copied'), findsOneWidget);
  });
}
