import 'instruction.dart';
import 'recipe_ingredient.dart';

class Recipe {
  final String id;
  final String name;
  final List<Instruction> instructions;
  final List<RecipeIngredient> ingredients;

  Recipe({
    required this.id,
    required this.name,
    required this.instructions,
    required this.ingredients,
  });
}
