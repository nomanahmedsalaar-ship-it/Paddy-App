import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:paddy_app/auth_flow.dart';
import 'package:paddy_app/main.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  test('rejects insecure non-local server URLs', () async {
    final auth = PaddyAuthService();
    addTearDown(auth.dispose);
    await expectLater(
      auth.signIn('http://public.example'),
      throwsA(isA<FormatException>()),
    );
  });

  testWidgets('shows trader and farmer preview workspaces', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WorkspacePage()));
    expect(find.text('Tijarat / Trader'), findsOneWidget);
    expect(find.text('Zaraat / Farmer'), findsOneWidget);
  });

  testWidgets('opens purchase entry from trader workspace', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WorkspacePage()));
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Nayi paddy kharid'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Nayi paddy kharid'), findsOneWidget);
    expect(find.text('Supplier / Bechnay walay ka naam'), findsOneWidget);
  });

  testWidgets('calculates purchase total and asks for confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: WorkspacePage()));
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Nayi paddy kharid'));
    await tester.pump(const Duration(milliseconds: 600));

    await tester.enterText(find.byType(TextFormField).at(0), 'Ali');
    await tester.enterText(find.byType(TextFormField).at(1), 'IRRI-6');
    await tester.enterText(find.byKey(const ValueKey('quantity')), '10');
    await tester.enterText(find.byKey(const ValueKey('rate')), '2500');
    await tester.pump();

    expect(find.text('Rs 25000.00'), findsOneWidget);
    await tester.tap(find.text('Kharid save karein'));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Kharid ki tasdeeq'), findsOneWidget);
    expect(find.textContaining('Kul raqam: Rs 25000.00'), findsOneWidget);
    expect(find.text('Save karein'), findsOneWidget);
  });

  testWidgets('does not open confirmation for missing supplier', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: WorkspacePage()));
    await tester.tap(find.text('Tijarat / Trader'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Nayi paddy kharid'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Kharid save karein'));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Kharid ki tasdeeq'), findsNothing);
    expect(find.text('Yeh maloomat zaroori hai'), findsNWidgets(2));
  });

  testWidgets('login screen offers Google sign up and server address', (
    tester,
  ) async {
    final auth = PaddyAuthService();
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LoginPage(auth: auth, onSignedIn: (_) {}),
      ),
    );
    expect(find.text('Paddy App'), findsOneWidget);
    expect(find.text('Google se Sign Up / Login'), findsOneWidget);
    expect(find.text('Paddy server address'), findsOneWidget);
  });

  testWidgets('first login asks user to create a workspace', (tester) async {
    final auth = PaddyAuthService();
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: WorkspaceSetupPage(
          auth: auth,
          session: const PaddyAuthSession(
            token: 'test-session',
            apiBaseUrl: 'https://paddy.example',
            needsWorkspaceSetup: true,
          ),
          onComplete: (_) {},
          onSignOut: () {},
        ),
      ),
    );
    expect(find.text('Aap ka kaam kis qisam ka hai?'), findsOneWidget);
    expect(find.text('Farmer / Kisan'), findsOneWidget);
    expect(find.text('Trader / Aarthi'), findsOneWidget);
  });

  testWidgets('signed-in user sees only their server-provided workspace', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WorkspacePage(
          workspaces: [
            {
              'id': 'farm-1',
              'name': 'Mera Khet',
              'workspace_type': 'farmer',
              'role': 'owner',
            },
          ],
        ),
      ),
    );
    expect(find.text('Mera Khet'), findsOneWidget);
    expect(find.text('Tijarat / Trader'), findsNothing);
    await tester.tap(find.text('Mera Khet'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Mera Khet'), findsOneWidget);
  });
}
