import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../data/database.dart' as db;
import '../models/meal_plan.dart';
import 'recipe_repository.dart';

class MealPlanRepository {
  final db.AppDatabase _db;
  final RecipeRepository _recipeRepository;
  final _uuid = const Uuid();

  MealPlanRepository(this._db, this._recipeRepository);

  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  Future<void> _ensurePlan(DateTime week) async {
    if (await _db.mealPlanDao.getMealPlanForWeek(week) != null) return;
    await _db.mealPlans.insertOne(
      db.MealPlansCompanion.insert(weekStartDate: week),
      mode: InsertMode.insertOrIgnore,
    );
  }

  Future<List<MealPlanEntryModel>> getMealPlanForWeek(
    DateTime weekStartDate,
  ) async {
    final week = _day(weekStartDate);
    await _ensurePlan(week);

    final entries = await _db.mealPlanDao.getEntriesForMealPlan(week);
    if (entries.isEmpty) return [];

    final rows = await _db.mealPlanDao.getRecipesForWeek(week);
    final recipes = {
      for (final recipe in await _recipeRepository.hydrateRecipes(
        {for (final row in rows) row.readTable(_db.recipes)}.toList(),
      ))
        recipe.id: recipe,
    };
    final planned = [
      for (final row in rows) row.readTable(_db.mealPlanEntryRecipes),
    ];

    /// The dishes of [entryId] below [parentId]: null gives the mains.
    List<MealPlanEntryRecipeModel> dishes(String entryId, String? parentId) => [
      for (final dish in planned)
        if (dish.mealPlanEntryId == entryId && dish.parentId == parentId)
          MealPlanEntryRecipeModel(
            id: dish.id,
            recipe: recipes[dish.recipeId]!,
            servings: dish.servings,
            sides: parentId == null ? dishes(entryId, dish.id) : const [],
          ),
    ];

    return [
      for (final entry in entries)
        MealPlanEntryModel(
          id: entry.id,
          date: entry.date,
          mealType: entry.mealType,
          recipes: dishes(entry.id, null),
        ),
    ];
  }

  /// The id of the entry for this meal, which is created if necessary.
  Future<String> _ensureEntry(
    DateTime weekStartDate,
    DateTime date,
    String mealType,
  ) async {
    final week = _day(weekStartDate), day = _day(date);
    await _ensurePlan(week);
    for (final entry in await _db.mealPlanDao.getEntriesForMealPlan(week)) {
      if (_day(entry.date) == day && entry.mealType == mealType) {
        return entry.id;
      }
    }
    final id = _uuid.v4();
    await _db.mealPlanEntries.insertOne(
      db.MealPlanEntriesCompanion.insert(
        id: id,
        weekStartDate: week,
        date: day,
        mealType: mealType,
      ),
    );
    return id;
  }

  Future<String> _addDish(
    String entryId,
    String recipeId,
    int servings,
    int ordering, {
    String? parentId,
  }) async {
    final id = _uuid.v4();
    await _db.mealPlanEntryRecipes.insertOne(
      db.MealPlanEntryRecipesCompanion.insert(
        id: id,
        mealPlanEntryId: entryId,
        recipeId: recipeId,
        servings: servings,
        parentId: Value(parentId),
        ordering: Value(ordering),
      ),
    );
    return id;
  }

  Future<void> addMealWithSides({
    required DateTime weekStartDate,
    required DateTime date,
    required String mealType,
    required String mainRecipeId,
    required int mainServings,
    required List<({String recipeId, int servings})> sides,
  }) => _db.transaction(() async {
    final entryId = await _ensureEntry(weekStartDate, date, mealType);
    final mainId = await _addDish(entryId, mainRecipeId, mainServings, 0);
    for (final (i, side) in sides.indexed) {
      await _addDish(
        entryId,
        side.recipeId,
        side.servings,
        i + 1,
        parentId: mainId,
      );
    }
  });

  Future<void> removeRecipeFromMeal(String entryRecipeId) =>
      _db.mealPlanDao.deleteMealPlanEntryRecipe(entryRecipeId);

  Future<void> updateServings(String entryRecipeId, int servings) =>
      (_db.update(_db.mealPlanEntryRecipes)
            ..where((t) => t.id.equals(entryRecipeId)))
          .write(db.MealPlanEntryRecipesCompanion(servings: Value(servings)));
}
