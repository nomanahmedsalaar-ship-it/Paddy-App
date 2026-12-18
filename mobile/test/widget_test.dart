import 'package:flutter_test/flutter_test.dart';
import 'package:paddy_app/main.dart';

void main() {
  testWidgets('shows trader and farmer workspaces', (tester) async {
    await tester.pumpWidget(const PaddyApp());
    expect(find.text('Tijarat / Trader'), findsOneWidget);
    expect(find.text('Zaraat / Farmer'), findsOneWidget);
  });

  testWidgets('opens trader munshi home', (tester) async {
    await tester.pumpWidget(const PaddyApp());
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pumpAndSettle();
    expect(find.text('Trader — Digital Munshi'), findsOneWidget);
    expect(find.text('Nayi kharid'), findsOneWidget);
  });
}
