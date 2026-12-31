import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foood/data/database.dart' as db;
import 'package:foood/main.dart';
import 'package:foood/notifiers/settings_notifier.dart';
import 'package:foood/pages/settings.dart';
import 'package:foood/providers/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool isOn(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;

  testWidgets('funky monkey mode is off by default and can be switched on', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pumpSettings(tester);
    expect(isOn(tester), isFalse);

    await tester.tap(find.text('Funky monkey mode'));
    await tester.pumpAndSettle();
    expect(isOn(tester), isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(FunkyMonkeyModeNotifier.storageKey), isTrue);
  });

  testWidgets('the choice is remembered', (tester) async {
    SharedPreferences.setMockInitialValues({
      FunkyMonkeyModeNotifier.storageKey: true,
    });
    await pumpSettings(tester);
    expect(isOn(tester), isTrue);
  });

  testWidgets('the drawer leads to the settings', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Funky monkey mode'), findsOneWidget);
  });
}
