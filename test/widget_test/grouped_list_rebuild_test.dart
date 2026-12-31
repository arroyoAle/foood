import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foood/data/database.dart' as db;
import 'package:foood/pages/shopping_lists/shopping_list_screen.dart';
import 'package:foood/pages/shopping_lists/shopping_list_tile.dart';
import 'package:foood/providers/providers.dart';
import 'package:foood/repositories/shopping_list_repository.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late db.AppDatabase database;

  setUp(() => database = db.AppDatabase(NativeDatabase.memory()));
  tearDown(() => database.close());

  Future<void> pumpList(
    WidgetTester tester,
    Map<String, List<String>> itemsByCategory,
  ) async {
    final repository = ShoppingRepository(database);
    final list = await database.shoppingDao.createList('Test List');
    for (final MapEntry(key: category, value: names)
        in itemsByCategory.entries) {
      for (final name in names) {
        await repository.addManualItem(
          shoppingListId: list.id,
          name: name,
          quantity: 1,
          units: 'kg',
          category: category,
        );
      }
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          activeShoppingListIdProvider.overrideWith((ref) => list.id),
        ],
        child: const MaterialApp(home: ShoppingListScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder checkboxOf(String name) => find.descendant(
    of: find.widgetWithText(ShoppingListTile, name),
    matching: find.byType(Checkbox),
  );

  testWidgets('ticking an item leaves the other tiles alone', (tester) async {
    await pumpList(tester, {
      'Dairy': ['Milk', 'Cheese'],
      'Produce': ['Apples', 'Bananas'],
    });
    Map<String, ShoppingListTile> tiles() => {
      for (final tile in tester.widgetList<ShoppingListTile>(
        find.byType(ShoppingListTile, skipOffstage: false),
      ))
        tile.listItem.item.name: tile,
    };

    final before = tiles();
    await tester.tap(checkboxOf('Milk'));
    await tester.pumpAndSettle();
    final after = tiles();

    expect(after['Milk']!.listItem.selected, isTrue);
    for (final name in ['Cheese', 'Apples', 'Bananas']) {
      expect(after[name], same(before[name]), reason: name);
    }

    // Reorder mode must still reach every tile, with an up-to-date index.
    await tester.tap(find.byIcon(Icons.swap_vert));
    await tester.pumpAndSettle();
    final reordering = tiles();
    expect(reordering.values.every((t) => t.isReorderMode), isTrue);
    expect(reordering['Cheese']!.index, 0);
    expect(reordering['Bananas']!.index, 1);
  });

  testWidgets(
    'a collapsed category stays collapsed when one above it empties',
    (tester) async {
      await pumpList(tester, {
        'Dairy': ['Milk'],
        'Produce': ['Apples'],
      });

      await tester.tap(find.text('Produce'));
      await tester.pumpAndSettle();
      expect(find.text('Produce (1)'), findsOneWidget);

      await tester.tap(checkboxOf('Milk'));
      await tester.pumpAndSettle();
      expect(find.text('Produce (1)'), findsOneWidget);
      expect(find.text('Dairy'), findsOneWidget);
    },
  );
}
