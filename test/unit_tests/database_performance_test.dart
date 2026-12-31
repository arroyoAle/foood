import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foood/data/database.dart' as db;
import 'package:foood/repositories/meal_plan_repository.dart';
import 'package:foood/repositories/recipe_repository.dart';
import 'package:foood/repositories/shopping_list_repository.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _SelectCounter extends QueryInterceptor {
  int selects = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    selects++;
    return super.runSelect(executor, statement, args);
  }
}

class _FakePathProvider extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  _FakePathProvider(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

void main() {
  final monday = DateTime.utc(2024, 1, 1);

  group('query count', () {
    late _SelectCounter counter;
    late db.AppDatabase database;
    late RecipeRepository recipes;
    late MealPlanRepository mealPlans;
    late ShoppingRepository shopping;

    setUp(() {
      counter = _SelectCounter();
      database = db.AppDatabase(NativeDatabase.memory().interceptWith(counter));
      recipes = RecipeRepository(database);
      mealPlans = MealPlanRepository(database, recipes);
      shopping = ShoppingRepository(database);
    });

    tearDown(() => database.close());

    Future<void> addRecipes(int from, int to) async {
      for (var i = from; i < to; i++) {
        final recipe = await recipes.createRecipe('Recipe $i');
        for (final name in ['Zucchini', 'Apple']) {
          final item = await shopping.findOrCreateItem(name: name, units: 'g');
          await recipes.addIngredient(recipe.id, item, i.toDouble(), 'g');
        }
        await recipes.addInstruction(recipe.id, 'First $i');
        await recipes.addInstruction(recipe.id, 'Second $i');
        await mealPlans.addMealWithSides(
          weekStartDate: monday,
          date: monday.add(Duration(days: i % 7)),
          mealType: 'Dinner',
          mainRecipeId: recipe.id,
          mainServings: 1,
          sides: [],
        );
      }
    }

    Future<int> selectsFor(Future<void> Function() action) async {
      counter.selects = 0;
      await action();
      return counter.selects;
    }

    test('does not grow with the number of recipes', () async {
      await addRecipes(0, 2);
      final allBefore = await selectsFor(recipes.getAllRecipes);
      final weekBefore = await selectsFor(
        () => mealPlans.getMealPlanForWeek(monday),
      );

      await addRecipes(2, 20);
      expect(await selectsFor(recipes.getAllRecipes), allBefore);
      expect(
        await selectsFor(() => mealPlans.getMealPlanForWeek(monday)),
        weekBefore,
      );
    });

    test('each recipe keeps its own rows in insertion order', () async {
      await addRecipes(0, 10);

      final all = await recipes.getAllRecipes();
      expect(all, hasLength(10));
      for (final (i, recipe) in all.indexed) {
        expect(recipe.name, 'Recipe $i');
        expect(recipe.ingredients.map((x) => x.item.name), [
          'Zucchini',
          'Apple',
        ]);
        expect(recipe.ingredients.map((x) => x.quantity), everyElement(i));
        expect(recipe.instructions.map((x) => x.text), [
          'First $i',
          'Second $i',
        ]);
      }
    });
  });

  test('a failed multi-step write leaves nothing behind', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await database.customStatement('PRAGMA foreign_keys = ON');
    final recipes = RecipeRepository(database);
    final main = await recipes.createRecipe('Burger');

    await expectLater(
      MealPlanRepository(database, recipes).addMealWithSides(
        weekStartDate: monday,
        date: monday,
        mealType: 'Lunch',
        mainRecipeId: main.id,
        mainServings: 1,
        sides: [(recipeId: 'missing', servings: 1)],
      ),
      throwsA(anything),
    );

    expect(await database.select(database.mealPlanEntryRecipes).get(), isEmpty);
    expect(await database.select(database.mealPlanEntries).get(), isEmpty);
  });

  test('the default connection opens and updates an existing file', () async {
    final dir = Directory.systemTemp.createTempSync('foood_test');
    final original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProvider(dir.path);
    addTearDown(() {
      PathProviderPlatform.instance = original;
      dir.deleteSync(recursive: true);
    });

    final existing = db.AppDatabase(
      NativeDatabase(File(p.join(dir.path, 'foood_app.db'))),
    );
    await RecipeRepository(existing).createRecipe('Pasta');
    await existing.close();

    var database = db.AppDatabase();
    final recipe = (await RecipeRepository(database).getAllRecipes()).single;
    expect(recipe.name, 'Pasta');
    await MealPlanRepository(
      database,
      RecipeRepository(database),
    ).addMealWithSides(
      weekStartDate: monday,
      date: monday,
      mealType: 'Lunch',
      mainRecipeId: recipe.id,
      mainServings: 2,
      sides: [(recipeId: recipe.id, servings: 3)],
    );
    await database.close();

    database = db.AppDatabase();
    final week = await MealPlanRepository(
      database,
      RecipeRepository(database),
    ).getMealPlanForWeek(monday);
    await database.close();
    final meal = week.single.recipes.single;
    expect(meal.servings, 2);
    expect(meal.sides.single.servings, 3);
  });
}
