import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../data/database.dart' as database;
import '../models/list_item.dart';
import '../models/item.dart';
import 'item_repository.dart';

const _uuid = Uuid();

class ShoppingRepository {
  final database.AppDatabase db;

  ShoppingRepository(this.db);

  Future<Item> findOrCreateItem({
    required String name,
    required String units,
    String category = 'Uncategorised',
  }) async {
    final existing = await db.shoppingDao.findItemByName(name);
    if (existing != null) return existing.toModel();

    final item = database.Item(
      id: _uuid.v4(),
      name: name,
      defaultUnits: units,
      category: category,
    );
    await db.items.insertOne(item);
    return item.toModel();
  }

  Future<ListItem> addManualItem({
    required String shoppingListId,
    required String name,
    required double quantity,
    required String units,
    String? category,
  }) => db.transaction(() async {
    final item = await findOrCreateItem(
      name: name,
      units: units,
      category: category ?? 'Uncategorised',
    );

    final inPantry = await db.shoppingDao.getPantryStock(item.id);
    final row = database.ShoppingListItem(
      id: _uuid.v4(),
      shoppingListId: shoppingListId,
      itemId: item.id,
      quantityRequired: quantity,
      quantityInPantry: inPantry,
      quantityToBuy: (quantity - inPantry).clamp(0.0, quantity),
      units: units,
      selected: false,
      ordering: await db.shoppingDao.getNextOrdering(shoppingListId),
    );
    await db.shoppingListItems.insertOne(row);
    return _toModel(row, item);
  });

  Future<List<ListItem>> getList(String shoppingListId) async => [
    for (final row in await db.shoppingDao.getItemsWithDetails(shoppingListId))
      _toModel(
        row.readTable(db.shoppingListItems),
        row.readTable(db.items).toModel(),
      ),
  ];

  static ListItem _toModel(database.ShoppingListItem row, Item item) =>
      ListItem(
        id: row.id,
        item: item,
        quantityRequired: row.quantityRequired,
        quantityInPantry: row.quantityInPantry,
        quantityToBuy: row.quantityToBuy,
        units: row.units,
        selected: row.selected,
        ordering: row.ordering,
      );

  Future<void> updateSelected(String listItemId, bool selected) =>
      db.shoppingDao.updateSelected(listItemId, selected);

  Future<void> updateManualItem({
    required String listItemId,
    required String itemId,
    required String name,
    required double quantity,
    required String units,
    required String category,
  }) => db.transaction(() async {
    await (db.update(db.items)..where((t) => t.id.equals(itemId))).write(
      database.ItemsCompanion(
        name: Value(name),
        category: Value(category),
        defaultUnits: Value(units),
      ),
    );

    final inPantry = await db.shoppingDao.getPantryStock(itemId);
    await (db.update(
      db.shoppingListItems,
    )..where((t) => t.id.equals(listItemId))).write(
      database.ShoppingListItemsCompanion(
        quantityRequired: Value(quantity),
        quantityToBuy: Value((quantity - inPantry).clamp(0.0, quantity)),
        units: Value(units),
      ),
    );
  });
}
