import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:stollmly/app_state.dart';
import 'package:stollmly/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Stollmly E2E navigation and UI smoke test', (tester) async {
    final state = await AppState.load();
    await tester.pumpWidget(StollmlyApp(state: state));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.byType(MainShell), findsOneWidget);
    expect(find.text('ホーム'), findsOneWidget);
    expect(find.text('トーク'), findsOneWidget);
    expect(find.text('キャラ'), findsOneWidget);
    expect(find.text('設定'), findsOneWidget);

    await tester.tap(find.text('トーク'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('キャラ'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('設定'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ホーム'));
    await tester.pumpAndSettle();
  });
}
