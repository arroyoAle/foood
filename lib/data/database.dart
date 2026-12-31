import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

part 'database.g.dart';

// --- Tables ---

class Items extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get defaultUnits => text()();
  TextColumn get category =>
      text().withDefault(const Constant('Uncategorised'))();

  @override
  Set<Column> get primaryKey => {id};
}

class PantryItems extends Table {
  TextColumn get id => text()();
  TextColumn get itemId => text().references(Items, #id)();
  RealColumn get quantity => real()();
  TextColumn get units => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class ShoppingLists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  DateTimeColumn get generatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class ShoppingListItems extends Table {
  TextColumn get id => text()();
  TextColumn get shoppingListId => text().references(ShoppingLists, #id)();
  TextColumn get itemId => text().references(Items, #id)();
  RealColumn get quantityRequired => real()();
  RealColumn get quantityInPantry => real()();
  RealColumn get quantityToBuy => real()();
  TextColumn get units => text()();
  BoolColumn get selected => boolean().withDefault(const Constant(false))();
  IntColumn get ordering => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class Recipes extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class RecipeIngredients extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text().references(Recipes, #id)();
  TextColumn get itemId => text().references(Items, #id)();
  RealColumn get quantity => real()();
  TextColumn get units => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class Instructions extends Table {
  TextColumn get id => text()();
  TextColumn get recipeId => text().references(Recipes, #id)();
  TextColumn get textContent => text()();
  IntColumn get ordering => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class MealPlans extends Table {
  DateTimeColumn get weekStartDate => dateTime()();

  @override
  Set<Column> get primaryKey => {weekStartDate};
}

class MealPlanEntries extends Table {
  TextColumn get id => text()();
  DateTimeColumn get weekStartDate =>
      dateTime().references(MealPlans, #weekStartDate)();
  DateTimeColumn get date => dateTime()();
  TextColumn get mealType => text()(); // breakfast, lunch, dinner, snack

  @override
  Set<Column> get primaryKey => {id};
}

class MealPlanEntryRecipes extends Table {
  TextColumn get id => text()();
  TextColumn get mealPlanEntryId => text().references(MealPlanEntries, #id)();
  TextColumn get recipeId => text().references(Recipes, #id)();
  IntColumn get servings => integer()();
  TextColumn get parentId =>
      text().nullable().references(MealPlanEntryRecipes, #id)();
  IntColumn get ordering => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

// --- DAO ---

@DriftAccessor(tables: [ShoppingListItems, Items, PantryItems])
class ShoppingDao extends DatabaseAccessor<AppDatabase>
    with _$ShoppingDaoMixin {
  ShoppingDao(super.db);

  Future<List<TypedResult>> getItemsWithDetails(String listId) =>
      (select(shoppingListItems).join([
              innerJoin(items, items.id.equalsExp(shoppingListItems.itemId)),
            ])
            ..where(shoppingListItems.shoppingListId.equals(listId))
            ..orderBy([
              OrderingTerm.asc(shoppingListItems.ordering),
              OrderingTerm.asc(items.category),
              OrderingTerm.asc(items.name),
            ]))
          .get();

  Future<Item?> findItemByName(String name) => (select(
    items,
  )..where((i) => i.name.lower().equals(name.toLowerCase()))).getSingleOrNull();

  Future<double> getPantryStock(String itemId) async {
    final row = await (select(
      pantryItems,
    )..where((p) => p.itemId.equals(itemId))).getSingleOrNull();
    return row?.quantity ?? 0;
  }

  Future<int> getNextOrdering(String listId) async {
    final query = selectOnly(shoppingListItems)
      ..addColumns([shoppingListItems.ordering.max()])
      ..where(shoppingListItems.shoppingListId.equals(listId));
    final result = await query.getSingleOrNull();
    return (result?.read(shoppingListItems.ordering.max()) ?? 0) + 1;
  }

  Future<void> updateSelected(String itemId, bool selected) =>
      (update(shoppingListItems)..where((i) => i.id.equals(itemId))).write(
        ShoppingListItemsCompanion(selected: Value(selected)),
      );

  Future<void> updateAllOrderings(List<({String id, int ordering})> updates) =>
      batch((batch) {
        for (final update in updates) {
          batch.update(
            shoppingListItems,
            ShoppingListItemsCompanion(ordering: Value(update.ordering)),
            where: (t) => t.id.equals(update.id),
          );
        }
      });

  Future<List<ShoppingList>> getAllLists() => select(shoppingLists).get();

  Future<ShoppingList> createList(String name) async {
    final list = ShoppingList(
      id: const Uuid().v4(),
      name: name,
      generatedAt: DateTime.now(),
    );
    await into(shoppingLists).insert(list);
    return list;
  }
}

@DriftAccessor(tables: [Recipes, RecipeIngredients, Instructions, Items])
class RecipeDao extends DatabaseAccessor<AppDatabase> with _$RecipeDaoMixin {
  RecipeDao(super.db);

  Future<List<Recipe>> getAllRecipes() => select(recipes).get();

  /// Ingredients of [recipeIds], or of every recipe when it is null.
  Future<List<TypedResult>> getIngredients({Iterable<String>? recipeIds}) {
    final query = select(recipeIngredients).join([
      innerJoin(items, items.id.equalsExp(recipeIngredients.itemId)),
    ])..orderBy([OrderingTerm.asc(recipeIngredients.rowId)]);
    if (recipeIds != null) {
      query.where(recipeIngredients.recipeId.isIn(recipeIds));
    }
    return query.get();
  }

  /// Instructions of [recipeIds], or of every recipe when it is null.
  Future<List<Instruction>> getInstructions({Iterable<String>? recipeIds}) {
    final query = select(instructions)
      ..orderBy([
        (t) => OrderingTerm.asc(t.ordering),
        (t) => OrderingTerm.asc(instructions.rowId),
      ]);
    if (recipeIds != null) {
      query.where((t) => t.recipeId.isIn(recipeIds));
    }
    return query.get();
  }

  Future<int> getNextInstructionOrdering(String recipeId) async {
    final query = selectOnly(instructions)
      ..addColumns([instructions.ordering.max()])
      ..where(instructions.recipeId.equals(recipeId));
    final result = await query.getSingleOrNull();
    return (result?.read(instructions.ordering.max()) ?? 0) + 1;
  }
}

@DriftAccessor(
  tables: [MealPlans, MealPlanEntries, MealPlanEntryRecipes, Recipes],
)
class MealPlanDao extends DatabaseAccessor<AppDatabase>
    with _$MealPlanDaoMixin {
  MealPlanDao(super.db);

  Future<MealPlan?> getMealPlanForWeek(DateTime weekStartDate) =>
      (select(mealPlans)
            ..where((t) => t.weekStartDate.equals(weekStartDate.toUtc())))
          .getSingleOrNull();

  Future<List<MealPlanEntry>> getEntriesForMealPlan(DateTime weekStartDate) =>
      (select(mealPlanEntries)
            ..where((t) => t.weekStartDate.equals(weekStartDate.toUtc()))
            ..orderBy([(t) => OrderingTerm.asc(t.date)]))
          .get();

  /// Recipes of every entry in the week, so callers need a single query.
  Future<List<TypedResult>> getRecipesForWeek(DateTime weekStartDate) =>
      (select(mealPlanEntryRecipes).join([
              innerJoin(
                mealPlanEntries,
                mealPlanEntries.id.equalsExp(
                  mealPlanEntryRecipes.mealPlanEntryId,
                ),
                useColumns: false,
              ),
              innerJoin(
                recipes,
                recipes.id.equalsExp(mealPlanEntryRecipes.recipeId),
              ),
            ])
            ..where(mealPlanEntries.weekStartDate.equals(weekStartDate.toUtc()))
            ..orderBy([
              OrderingTerm.asc(mealPlanEntryRecipes.ordering),
              OrderingTerm.asc(mealPlanEntryRecipes.rowId),
            ]))
          .get();

  Future<void> deleteMealPlanEntryRecipe(String id) => transaction(() async {
    // Also delete any sides where this recipe is the parent
    await (delete(
      mealPlanEntryRecipes,
    )..where((t) => t.parentId.equals(id))).go();
    await (delete(mealPlanEntryRecipes)..where((t) => t.id.equals(id))).go();
  });
}

// --- Database ---

@DriftDatabase(
  tables: [
    Items,
    PantryItems,
    ShoppingLists,
    ShoppingListItems,
    Recipes,
    RecipeIngredients,
    Instructions,
    MealPlans,
    MealPlanEntries,
    MealPlanEntryRecipes,
  ],
  daos: [ShoppingDao, RecipeDao, MealPlanDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(mealPlans);
        await m.createTable(mealPlanEntries);
        await m.createTable(mealPlanEntryRecipes);
      }
      if (from < 3) {
        await m.drop(mealPlanEntryRecipes);
        await m.createTable(mealPlanEntryRecipes);
      }
      if (from < 4) {
        await m.drop(mealPlans);
        await m.createTable(mealPlans);
      }
      if (from < 5) {
        await m.drop(mealPlanEntries);
        await m.drop(mealPlans);
        await m.createTable(mealPlans);
        await m.createTable(mealPlanEntries);
      }
      if (from < 7) {
        final columnNames = await customSelect(
          'PRAGMA table_info(meal_plan_entry_recipes)',
        ).get().then((rows) => rows.map((row) => row.read<String>('name')));

        if (!columnNames.contains('parent_id')) {
          await m.addColumn(
            mealPlanEntryRecipes,
            mealPlanEntryRecipes.parentId,
          );
        }
        if (!columnNames.contains('ordering')) {
          await m.addColumn(
            mealPlanEntryRecipes,
            mealPlanEntryRecipes.ordering,
          );
        }
      }
    },
  );
}

LazyDatabase _openConnection() => LazyDatabase(() async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File(p.join(dir.path, 'foood_app.db'));
  // Run SQLite on its own isolate so queries never block the UI.
  return NativeDatabase.createInBackground(file);
});
