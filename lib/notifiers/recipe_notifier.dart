import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/item.dart';
import '../models/recipe.dart';
import '../providers/providers.dart';
import '../repositories/recipe_repository.dart';

class RecipeNotifier extends AsyncNotifier<List<Recipe>> {
  @override
  Future<List<Recipe>> build() =>
      ref.read(recipeRepositoryProvider).getAllRecipes();

  /// Makes a change and loads the recipes again.
  Future<void> _change(
    Future<void> Function(RecipeRepository repository) change,
  ) async {
    state = await AsyncValue.guard(() async {
      final repository = ref.read(recipeRepositoryProvider);
      await change(repository);
      return repository.getAllRecipes();
    });
  }

  Future<void> createRecipe(String name) =>
      _change((repository) => repository.createRecipe(name));

  Future<void> addIngredient(
    String recipeId,
    Item item,
    double quantity,
    String units,
  ) => _change(
    (repository) => repository.addIngredient(recipeId, item, quantity, units),
  );

  Future<void> addInstruction(String recipeId, String text) =>
      _change((repository) => repository.addInstruction(recipeId, text));

  Future<void> updateRecipeName(String recipeId, String name) =>
      _change((repository) => repository.updateRecipeName(recipeId, name));

  Future<void> updateIngredient({
    required String ingredientId,
    required String itemId,
    required double quantity,
    required String units,
  }) => _change(
    (repository) =>
        repository.updateIngredient(ingredientId, itemId, quantity, units),
  );

  Future<void> updateInstruction({
    required String instructionId,
    required String text,
  }) => _change(
    (repository) => repository.updateInstruction(instructionId, text),
  );
}
