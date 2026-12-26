import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_app/main.dart';

void main() {
  testWidgets('shows trader and farmer workspaces', (tester) async {
    await tester.pumpWidget(const PaddyApp());
    expect(find.text('Tijarat / Trader'), findsOneWidget);
    expect(find.text('Zaraat / Farmer'), findsOneWidget);
  });

  testWidgets('opens purchase entry from trader workspace', (tester) async {
    await tester.pumpWidget(const PaddyApp());
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nayi kharid'));
    await tester.pumpAndSettle();
    expect(find.text('Nayi paddy kharid'), findsOneWidget);
    expect(find.text('Supplier / Bechnay walay ka naam'), findsOneWidget);
  });

  testWidgets('calculates purchase total and asks for confirmation',
      (tester) async {
    await tester.pumpWidget(const PaddyApp());
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nayi kharid'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Ali');
    await tester.enterText(find.byType(TextFormField).at(1), 'IRRI-6');
    await tester.enterText(find.byKey(const ValueKey('quantity')), '10');
    await tester.enterText(find.byKey(const ValueKey('rate')), '2500');
    await tester.pump();

    expect(find.text('PKR 25000.00'), findsOneWidget);
    final confirmButton = find.text('Tafseel check aur tasdeeq karein');
    await tester.scrollUntilVisible(confirmButton, 300);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    expect(find.text('Kharid ki tasdeeq'), findsOneWidget);
    expect(find.textContaining('Kul raqam: PKR 25000.00'), findsOneWidget);
    expect(find.text('Haan, tasdeeq'), findsOneWidget);
  });

  testWidgets('does not open confirmation for missing supplier',
      (tester) async {
    await tester.pumpWidget(const PaddyApp());
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nayi kharid'));
    await tester.pumpAndSettle();

    final confirmButton = find.text('Tafseel check aur tasdeeq karein');
    await tester.scrollUntilVisible(confirmButton, 300);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    expect(find.text('Kharid ki tasdeeq'), findsNothing);
    expect(find.text('Yeh maloomat zaroori hai'), findsNWidgets(2));
  });
}
