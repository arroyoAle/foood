import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../data/database.dart' as db;
import '../models/recipe.dart';
import '../models/item.dart';
import '../models/recipe_ingredient.dart';
import '../models/instruction.dart';
import 'item_repository.dart';

class RecipeRepository {
  final db.AppDatabase _db;
  final _uuid = const Uuid();

  RecipeRepository(this._db);

  Future<List<Recipe>> getAllRecipes() async {
    final recipeRows = await _db.recipeDao.getAllRecipes();
    return _hydrate(
      recipeRows,
      await _db.recipeDao.getIngredients(),
      await _db.recipeDao.getInstructions(),
    );
  }

  /// Loads the ingredients and instructions of [rows] in two queries,
  /// however many recipes there are.
  Future<List<Recipe>> hydrateRecipes(List<db.Recipe> rows) async {
    if (rows.isEmpty) return [];
    final ids = {for (final row in rows) row.id};
    return _hydrate(
      rows,
      await _db.recipeDao.getIngredients(recipeIds: ids),
      await _db.recipeDao.getInstructions(recipeIds: ids),
    );
  }

  List<Recipe> _hydrate(
    List<db.Recipe> rows,
    List<TypedResult> ingredientRows,
    List<db.Instruction> instructionRows,
  ) {
    final ingredients = <String, List<RecipeIngredient>>{};
    for (final result in ingredientRows) {
      final recipeIngredient = result.readTable(_db.recipeIngredients);
      (ingredients[recipeIngredient.recipeId] ??= []).add(
        RecipeIngredient(
          id: recipeIngredient.id,
          item: result.readTable(_db.items).toModel(),
          quantity: recipeIngredient.quantity,
          units: recipeIngredient.units,
        ),
      );
    }

    final instructions = <String, List<Instruction>>{};
    for (final row in instructionRows) {
      (instructions[row.recipeId] ??= []).add(
        Instruction(id: row.id, text: row.textContent),
      );
    }

    return [
      for (final row in rows)
        Recipe(
          id: row.id,
          name: row.name,
          instructions: instructions[row.id] ?? [],
          ingredients: ingredients[row.id] ?? [],
        ),
    ];
  }

  Future<Recipe> createRecipe(String name) async {
    final id = _uuid.v4();
    await _db.recipes.insertOne(db.Recipe(id: id, name: name));
    return Recipe(id: id, name: name, instructions: [], ingredients: []);
  }

  Future<void> addIngredient(
    String recipeId,
    Item item,
    double quantity,
    String units,
  ) => _db.recipeIngredients.insertOne(
    db.RecipeIngredientsCompanion.insert(
      id: _uuid.v4(),
      recipeId: recipeId,
      itemId: item.id,
      quantity: quantity,
      units: units,
    ),
  );

  Future<void> addInstruction(String recipeId, String text) async {
    await _db.instructions.insertOne(
      db.InstructionsCompanion.insert(
        id: _uuid.v4(),
        recipeId: recipeId,
        textContent: text,
        ordering: await _db.recipeDao.getNextInstructionOrdering(recipeId),
      ),
    );
  }

  Future<void> updateRecipeName(String recipeId, String name) =>
      (_db.update(_db.recipes)..where((t) => t.id.equals(recipeId))).write(
        db.RecipesCompanion(name: Value(name)),
      );

  Future<void> updateIngredient(
    String ingredientId,
    String itemId,
    double quantity,
    String units,
  ) =>
      (_db.update(
        _db.recipeIngredients,
      )..where((t) => t.id.equals(ingredientId))).write(
        db.RecipeIngredientsCompanion(
          itemId: Value(itemId),
          quantity: Value(quantity),
          units: Value(units),
        ),
      );

  Future<void> updateInstruction(String instructionId, String text) =>
      (_db.update(_db.instructions)..where((t) => t.id.equals(instructionId)))
          .write(db.InstructionsCompanion(textContent: Value(text)));
}
